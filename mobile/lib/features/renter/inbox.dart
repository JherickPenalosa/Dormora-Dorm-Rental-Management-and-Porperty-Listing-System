import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/dormora_mark.dart';
import '../../core/network/api.dart';
import 'feed.dart';
import 'renter_intro.dart';

class Inbox extends StatefulWidget {
  const Inbox({
    super.key,
    required this.api,
    required this.expired,
    required this.changed,
    this.initial,
    this.owner = false,
  });
  final bool owner;
  final DormoraApi api;
  final VoidCallback expired, changed;
  final int? initial;
  @override
  State<Inbox> createState() => InboxState();
}

class InboxState extends State<Inbox> {
  String? decision;
  final search = TextEditingController(), reply = TextEditingController();
  final scroll = ScrollController();
  List<Map> items = [], messages = [];
  Map? selected;
  int? target;
  String filter = 'all', error = '', notice = '';
  bool loading = false,
      sending = false,
      confirm = false,
      canReply = false,
      older = false;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    target = widget.initial;
    refresh();
  }

  @override
  void dispose() {
    search.dispose();
    reply.dispose();
    scroll.dispose();
    super.dispose();
  }

  String time(dynamic input) {
    final value = DateTime.tryParse('$input');
    return value == null
        ? ''
        : DateFormat('MMM d, y · h:mm a')
              .format(value.toUtc().add(const Duration(hours: 8)));
  }

  bool back() {
    if (sending) return true;
    if (target == null) return false;
    revision++;
    setState(() {
      target = null;
      decision = null;
      selected = null;
      error = '';
      notice = '';
      confirm = false;
      loading = false;
      messages = [];
      reply.clear();
    });
    return true;
  }

  void latest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && scroll.hasClients) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> refresh({bool threadOnly = false}) async {
    if (sending) return;
    final generation = ++revision;
    final id = target;
    setState(() {
      loading = true;
      decision = null;
      error = '';
      canReply = false;
      confirm = false;
    });
    try {
      if (!threadOnly) {
        final data = widget.owner
            ? await widget.api.ownerInquiries()
            : await widget.api.renterData('rental-inquiries/mine');
        if (!mounted || generation != revision) return;
        items = (data['inquiries'] as List).cast<Map>().toList();
      }
      if (id == null) return;
      final row = items.where((r) => r['id'] == id).firstOrNull;
      if (row == null) {
        error = 'This inquiry is no longer available.';
        return;
      }
      final data = await widget.api.renterData('rental-inquiries/$id/messages');
      if (!mounted || generation != revision) return;
      final info = data['inquiry'];
      if (info is! Map || info['id'] != id || data['messages'] is! List) {
        throw const FormatException();
      }
      selected = {...row, ...info};
      items[items.indexOf(row)] = selected!;
      messages = (data['messages'] as List).cast<Map>().toList();
      older = data['has_older_replies'] == true;
      canReply =
          info['can_reply'] == true &&
          ['pending', 'accepted'].contains(info['status']);
      latest();
    } catch (e) {
      if (!mounted || generation != revision) return;
      if (e is DioException && e.response?.statusCode == 401) {
        widget.expired();
        return;
      }
      error = 'Could not load your inquiries. Check your connection and retry.';
    } finally {
      if (mounted && generation == revision) setState(() => loading = false);
    }
  }

  Future<void> submit({bool withdraw = false, bool review = false}) async {
    final row = selected;
    if (sending || loading || row == null || error.isNotEmpty) return;
    final id = row['id'] as int;
    final text = reply.text.trim();
    if (review) {
      if (!widget.owner || decision == null || row['status'] != 'pending') {
        return;
      }
    } else if (withdraw
        ? (widget.owner || !confirm || row['status'] != 'pending')
        : (!canReply || text.isEmpty || text.length > 1000)) {
      return;
    }
    setState(() {
      sending = true;
      notice = '';
    });
    try {
      if (review) {
        final choice = decision!;
        await widget.api.reviewInquiry(id, choice);
        if (!mounted) return;
        row['status'] = choice;
        if (choice == 'rejected') reply.clear();
        notice = choice == 'accepted'
            ? 'Inquiry accepted. No room has been assigned.'
            : 'Inquiry rejected.';
        sending = false;
        widget.changed();
        await refresh(threadOnly: true);
      } else if (withdraw) {
        await widget.api.withdraw(id);
        if (!mounted) return;
        row['status'] = 'withdrawn';
        canReply = false;
        confirm = false;
        reply.clear();
        notice = 'Inquiry withdrawn.';
        widget.changed();
      } else {
        final saved = await widget.api.reply(id, text);
        if (!mounted) return;
        messages.add(saved);
        reply.clear();
        latest();
      }
    } catch (e) {
      if (!mounted) return;
      final code = e is DioException ? e.response?.statusCode : null;
      if (code == 401) {
        widget.expired();
        return;
      }
      confirm = false;
      decision = null;
      if (code == 409 || code == 404) {
        sending = false;
        notice = 'This inquiry changed. Check its latest status.';
        await refresh();
        if (mounted) widget.changed();
      } else if (code == 429) {
        notice = 'Too many requests. Please wait before trying again.';
      } else if (code == 422 || code == 400 || code == 403) {
        notice = 'Request declined. Check your details and refresh.';
      } else {
        error = review
            ? 'Decision unconfirmed. Refresh to check the inquiry status.'
            : withdraw
            ? 'Withdrawal unconfirmed. Refresh to check the status.'
            : 'Delivery unconfirmed. Refresh and check the conversation before sending again.';
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  ColorScheme get colors => Theme.of(context).colorScheme;
  InputDecoration field(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: colors.surfaceContainerLowest,
    prefixIconColor: colors.primary,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.outlineVariant),
    ),
  );

  IconData statusIcon(String key) => switch (key) {
    'pending' => Icons.schedule,
    'accepted' => Icons.check_circle_outline,
    'rejected' => Icons.cancel_outlined,
    'withdrawn' => Icons.undo,
    _ => Icons.inbox_outlined,
  };

  Widget renterIdentity(Map row) {
    final name = row['renter_username']?.toString().trim() ?? '';
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: colors.primary.withValues(alpha: .12),
          foregroundColor: colors.primary,
          child: Text(
            name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            name.isEmpty ? 'Renter' : name,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ),
      ],
    );
  }

  Widget badge(String value) {
    final dark = colors.brightness == Brightness.dark;
    final tone = switch (value) {
      'pending' => dark ? Colors.amber : Colors.brown.shade800,
      'accepted' => colors.primary,
      'rejected' => colors.error,
      _ => colors.onSurfaceVariant,
    };
    return Container(
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .12),
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Text(
        status(value),
        style: TextStyle(
          color: tone,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget card(Map r) {
    final id = r['id'] as int;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: colors.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(18),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          FocusScope.of(context).unfocus();
          target = id;
          refresh(threadOnly: true);
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Inquiry #$id',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  badge(r['status']),
                ],
              ),
              if (widget.owner) ...[
                renterIdentity(r),
                Row(
                  children: [
                    Icon(
                      Icons.apartment_outlined,
                      color: colors.primary,
                      size: 18,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        r['property_name'] ?? 'Property',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ] else
                Text(
                  r['property_name'] ?? 'Property',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              if (r['property_address'] != null)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        r['property_address'],
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: .065),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  r['message'] ?? 'No message included.',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      time(r['created_at']),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  Icon(Icons.chevron_right, color: colors.primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget failure() => Column(
    children: [
      Text(error),
      TextButton(onPressed: refresh, child: const Text('Retry')),
    ],
  );
  static const statuses = [
    'all',
    'pending',
    'accepted',
    'rejected',
    'withdrawn',
  ];
  String filterLabel(String key) {
    final count = key == 'all'
        ? items.length
        : items.where((row) => row['status'] == key).length;
    return "${key == 'all' ? 'All' : status(key)} $count";
  }

  Widget list() {
    final query = search.text.trim().toLowerCase();
    final results = items
        .where(
          (r) =>
              (filter == 'all' || r['status'] == filter) &&
              "${r['property_name']} ${r[widget.owner ? 'renter_username' : 'property_address'] ?? ''}"
                  .toLowerCase()
                  .contains(query),
        )
        .toList();
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView(
        padding: const EdgeInsets.all(16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          RenterIntro(
            title: widget.owner ? 'Review requests' : 'Your rental inquiries',
            subtitle: widget.owner
                ? 'Chat with renters about your listings.'
                : 'Track requests and chat with property owners.',
            art: const _InquiryArt(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: search,
            onChanged: (_) => setState(() {}),
            decoration:
                field(
                  widget.owner ? 'Property or renter' : 'Property or address',
                ).copyWith(
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () => setState(search.clear),
                          icon: const Icon(Icons.close),
                        ),
                ),
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (_, box) {
              if (widget.owner &&
                  (box.maxWidth < 368 ||
                      MediaQuery.textScalerOf(context).scale(16) > 20)) {
                return DropdownButtonFormField<String>(
                  initialValue: filter,
                  isExpanded: true,
                  itemHeight: null,
                  decoration: field('Status').copyWith(
                    labelText: 'Status',
                    prefixIcon: Icon(statusIcon(filter)),
                  ),
                  items: [
                    for (final key in statuses)
                      DropdownMenuItem(
                        value: key,
                        child: Text(filterLabel(key)),
                      ),
                  ],
                  onChanged: (key) {
                    if (key != null) setState(() => filter = key);
                  },
                );
              }
              return Wrap(
                spacing: 6,
                children: [
                  for (final key in statuses)
                    ChoiceChip(
                      avatar: widget.owner
                          ? Icon(
                              statusIcon(key),
                              size: 17,
                              color: filter == key
                                  ? colors.onPrimary
                                  : colors.primary,
                            )
                          : null,
                      shape: const StadiumBorder(),
                      selectedColor: colors.primary,
                      labelStyle: TextStyle(
                        color: filter == key
                            ? colors.onPrimary
                            : colors.onSurface,
                        fontWeight: filter == key
                            ? FontWeight.bold
                            : FontWeight.w500,
                      ),
                      side: BorderSide(
                        color: filter == key
                            ? colors.primary
                            : colors.outlineVariant,
                      ),
                      showCheckmark: false,
                      label: Text(filterLabel(key)),
                      selected: filter == key,
                      onSelected: (_) => setState(() => filter = key),
                    ),
                ],
              );
            },
          ),
          if (widget.owner && !loading && error.isEmpty && items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '${results.length} of ${items.length} shown',
                  style: Theme.of(context).textTheme.labelMedium
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ),
            ),
          const SizedBox(height: 14),
          if (loading)
            const LinearProgressIndicator()
          else if (error.isNotEmpty)
            failure()
          else if (results.isEmpty)
            Text(
              items.isEmpty
                  ? widget.owner
                        ? 'New rental inquiries will appear here.'
                        : 'No inquiries yet. Browse dorms to contact a property owner.'
                  : 'No matching inquiries. Try a different search or status.',
            )
          else
            for (final r in results) card(r),
        ],
      ),
    );
  }

  Widget bubble(Map m) {
    final own =
        m['sender_role'] == (widget.owner ? 'property_owner' : 'renter');
    return Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: .9,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: own
                ? colors.primary.withValues(alpha: .13)
                : colors.surfaceContainerLowest,
            border: Border.all(
              color: own
                  ? colors.primary.withValues(alpha: .2)
                  : colors.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(18).copyWith(
              bottomRight: Radius.circular(own ? 4 : 18),
              bottomLeft: Radius.circular(own ? 18 : 4),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Text(
                own
                    ? 'You'
                    : widget.owner
                    ? (selected?['renter_username'] ?? 'Renter')
                    : 'Property owner',
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SelectableText(m['message_text'] ?? ''),
              Text(
                time(m['created_at']),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget reviewPanel(Map row) {
    final accept = decision == 'accepted';
    final tone = decision == 'rejected' ? colors.error : colors.primary;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      color: tone.withValues(alpha: .06),
      elevation: 0,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: tone.withValues(alpha: .3)),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              children: [
                Icon(
                  decision == null
                      ? Icons.fact_check_outlined
                      : statusIcon(decision!),
                  color: tone,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    decision == null
                        ? 'Review request'
                        : accept
                        ? 'Accept inquiry?'
                        : 'Reject inquiry?',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800, color: tone),
                  ),
                ),
              ],
            ),
            if (decision == null) ...[
              const Text(
                'Accepting leaves room assignment and rent records unchanged.',
              ),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 10,
                children: [
                  for (final choice in ['rejected', 'accepted'])
                    FilledButton.icon(
                      icon: Icon(
                        choice == 'accepted' ? Icons.check : Icons.close,
                        size: 18,
                      ),
                      onPressed: sending
                          ? null
                          : () {
                              FocusScope.of(context).unfocus();
                              setState(() => decision = choice);
                              latest();
                            },
                      style: choice == 'rejected'
                          ? FilledButton.styleFrom(
                              foregroundColor: colors.error,
                              backgroundColor: colors.surface,
                              side: BorderSide(
                                color: colors.error.withValues(alpha: .5),
                              ),
                            )
                          : null,
                      label: Text(choice == 'accepted' ? 'Accept' : 'Reject'),
                    ),
                ],
              ),
            ] else ...[
              Text(
                "${row['renter_username'] ?? 'Renter'} at ${row['property_name'] ?? 'this property'}",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(
                accept ? 'You can assign a room separately in Tenants.' : 'This closes the conversation and discards any unsent reply.',
              ),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: sending
                        ? null
                        : () => setState(() => decision = null),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: sending ? null : () => submit(review: true),
                    style: accept
                        ? null
                        : FilledButton.styleFrom(
                            backgroundColor: colors.error,
                            foregroundColor: colors.onError,
                          ),
                    child: Text(
                      accept ? 'Confirm acceptance' : 'Confirm rejection',
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (target == null) return list();
    final r = selected;
    return Column(
      children: [
        if (!widget.owner)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: sending ? null : back,
              icon: const Icon(Icons.arrow_back),
              label: const Text('All inquiries'),
            ),
          ),
        if (loading) const LinearProgressIndicator(),
        Expanded(
          child: SingleChildScrollView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (r != null) ...[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.primary.withValues(alpha: .08),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 6,
                      children: [
                        Text(
                          r['property_name'] ?? 'Property',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        if (widget.owner) renterIdentity(r),
                        if (widget.owner && r['reviewed_at'] != null)
                          Text("Reviewed · ${time(r['reviewed_at'])}"),
                        if (r['property_address'] != null)
                          Text(r['property_address']),
                        Divider(color: colors.outlineVariant),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('Inquiry #$target'),
                            badge(r['status']),
                          ],
                        ),
                        if (r['monthly_rent'] != null)
                          Text(
                            "${peso(r['monthly_rent'])} / month",
                            style: TextStyle(
                              color: colors.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        Text(
                          "Preferred move-in · ${r['preferred_move_in_date'] == null ? 'Not specified' : date(r['preferred_move_in_date'])}",
                        ),
                        Text("Submitted · ${time(r['created_at'])}"),
                        if (r['status'] == 'accepted')
                          const Text(
                            'Acceptance does not assign a room or create a rental agreement.',
                          ),
                      ],
                    ),
                  ),
                  if (!widget.owner &&
                      r['status'] == 'pending' &&
                      !loading &&
                      error.isEmpty)
                    if (!confirm)
                      TextButton(
                        onPressed: sending
                            ? null
                            : () => setState(() => confirm = true),
                        child: Text(
                          'Withdraw inquiry',
                          style: TextStyle(color: colors.error),
                        ),
                      )
                    else ...[
                      const Text(
                        'Withdraw this inquiry? This closes the conversation and cannot be undone.',
                      ),
                      Wrap(
                        alignment: WrapAlignment.end,
                        children: [
                          TextButton(
                            onPressed: sending
                                ? null
                                : () => setState(() => confirm = false),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: sending
                                ? null
                                : () => submit(withdraw: true),
                            child: Text(
                              'Confirm withdrawal',
                              style: TextStyle(color: colors.error),
                            ),
                          ),
                        ],
                      ),
                    ],
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.forum_outlined,
                          color: colors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Conversation',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (older)
                    const Text('Only the latest 200 replies are shown.'),
                  if (messages.isEmpty) const Text('No messages yet.'),
                  for (final m in messages) bubble(m),
                  if (widget.owner &&
                      r['status'] == 'pending' &&
                      !loading &&
                      error.isEmpty)
                    reviewPanel(r),
                  if (!canReply && !loading && error.isEmpty)
                    const Text('This conversation is read-only.'),
                ],
                if (error.isNotEmpty) failure(),
                if (notice.isNotEmpty)
                  Semantics(liveRegion: true, child: Text(notice)),
                if (sending) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
        if (canReply && !confirm && decision == null && error.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: reply,
                    enabled: !sending,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1000,
                    decoration: field(
                      widget.owner ? 'Reply to renter' : 'Reply to owner',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ValueListenableBuilder(
                  valueListenable: reply,
                  builder: (_, value, _) => IconButton.filled(
                    tooltip: 'Send reply',
                    onPressed: sending || value.text.trim().isEmpty
                        ? null
                        : () => submit(),
                    icon: const Icon(Icons.send_outlined),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _InquiryArt extends StatelessWidget {
  const _InquiryArt();
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox(
        width: MediaQuery.sizeOf(context).width < 360 ? 78 : 104,
        height: 84,
        child: FittedBox(
          child: SizedBox(
            width: 112,
            height: 84,
            child: IconTheme(
              data: IconThemeData(color: colors.primary),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircleAvatar(
                    radius: 40,
                    backgroundColor: colors.primary.withValues(alpha: .09),
                  ),
                  const DormoraMark(size: 76),
                  Positioned(
                    left: 4,
                    bottom: 6,
                    child: ColoredBox(
                      color: colors.surface,
                      child: const Icon(Icons.mail_outline, size: 36),
                    ),
                  ),
                  Positioned(
                    right: 2,
                    top: 8,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(Icons.chat_bubble, size: 38),
                        Icon(
                          Icons.more_horiz,
                          size: 24,
                          color: colors.onPrimary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
