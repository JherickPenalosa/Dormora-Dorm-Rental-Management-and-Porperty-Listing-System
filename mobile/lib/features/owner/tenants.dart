import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'owner_access.dart';
import '../renter/renter_intro.dart';

import '../../core/network/api.dart';
import '../renter/feed.dart' show date, peso;

class OwnerTenants extends StatefulWidget {
  const OwnerTenants({
    super.key,
    required this.api,
    required this.expired,
    required this.changed,
    required this.back,
  });
  final DormoraApi api;
  final VoidCallback expired, changed, back;
  @override
  State<OwnerTenants> createState() => OwnerTenantsState();
}

class OwnerTenantsState extends State<OwnerTenants> {
  bool get keepOnTabChange => assigning != null || busy;
  final search = TextEditingController();
  final scroll = ScrollController();
  List<Map> rows = [], ready = [];
  bool busy = false, failed = false;
  String filter = 'All', notice = '';
  Map? assigning, ending;

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    search.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> reload({String message = ''}) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
      ending = null;
      notice = message;
    });
    try {
      final (records, data) = await (
        widget.api.ownerTenancies(),
        widget.api.ownerInquiries(),
      ).wait;
      if (!mounted) return;
      final used = records.map((r) => r['inquiry_id']).toSet();
      final active = records
          .where((r) => r['status'] == 'active')
          .map((r) => r['renter_user_id'])
          .toSet();
      ready = (data['inquiries'] as List)
          .cast<Map>()
          .where(
            (r) =>
                r['status'] == 'accepted' &&
                !used.contains(r['id']) &&
                !active.contains(r['renter_user_id']),
          )
          .toList();
      rows = records;
    } catch (e) {
      if (!mounted) return;
      failed = true;
      if (e is ParallelWaitError) {
        for (final err in [e.errors.$1, e.errors.$2]) {
          if (err?.error is DioException &&
              (err.error as DioException).response?.statusCode == 401) {
            widget.expired();
            break;
          }
        }
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save({Map<String, dynamic>? terms}) async {
    if (busy || failed) return;
    final end = ending;
    if (terms == null && end == null) return;
    setState(() {
      busy = true;
      notice = '';
    });
    var message = terms == null
        ? 'Tenancy ended.'
        : 'Room assigned. Rent charges are managed separately.';
    try {
      if (terms != null) {
        await widget.api.assignTenant(terms);
      } else {
        await widget.api.endTenancy(end!['id']);
      }
    } catch (e) {
      if (!mounted) return;
      final code = e is DioException ? e.response?.statusCode : null;
      if (code == 401) {
        widget.expired();
        return;
      }
      if (code == 400 || code == 422 || code == 403 || code == 429) {
        final body = (e as DioException).response?.data;
        setState(() {
          busy = false;
          notice = body is Map && body['detail'] is String
              ? body['detail']
              : 'Request declined. Check your details and try again.';
        });
        return;
      }
      message = code == 409 || code == 404
          ? 'The assignment is no longer available. Check the latest records.'
          : 'Update unconfirmed. Check your records before trying again.';
    }
    if (!mounted) return;
    assigning = null;
    ending = null;
    busy = false;
    filter = 'All';
    search.clear();
    if (scroll.hasClients) scroll.jumpTo(0);
    widget.changed();
    await reload(message: message);
  }

  void back() {
    if (busy) return;
    if (assigning != null || ending != null) {
      setState(() {
        assigning = null;
        ending = null;
        notice = '';
      });
    } else {
      widget.back();
    }
  }

  Widget record(Map r) {
    final theme = Theme.of(context);
    final active = r['status'] == 'active';
    final future = '${r['move_in_date']}'.compareTo(_today()) > 0;
    final colors = theme.colorScheme;
    final tone = !active
        ? colors.onSurfaceVariant
        : future
        ? (theme.brightness == Brightness.dark
              ? Colors.amber
              : Colors.brown.shade800)
        : colors.primary;
    final name = r['renter_username']?.toString().trim() ?? '';
    return Card(
      color: colors.surfaceContainerLowest,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: colors.outlineVariant),
      ),
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: colors.primary.withValues(alpha: .12),
                  foregroundColor: colors.primary,
                  child: Text(
                    name.isEmpty ? 'R' : name.characters.first.toUpperCase(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    name.isEmpty ? 'Renter' : name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              "${r['property_name']} \u00b7 ${r['room_label']}",
              style: theme.textTheme.titleSmall,
            ),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 6,
              spacing: 6,
              children: [
                Text(
                  "Tenancy #${r['id']} \u00b7 Inquiry #${r['inquiry_id']}",
                  style: theme.textTheme.bodySmall,
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 5,
                    horizontal: 10,
                  ),
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    active ? (future ? 'Scheduled' : 'Active') : 'Ended',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: tone,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(),
            for (final (label, value) in [
              ('Monthly rent', peso(r['monthly_rent'])),
              ('Rent due', "Day ${r['rent_due_day']}"),
              ('Move-in', date(r['move_in_date'])),
              if (!active) ('Move-out', date(r['move_out_date'])),
            ])
              Wrap(
                spacing: 10,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text(label, style: TextStyle(color: colors.onSurfaceVariant)),
                  Text(
                    value,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: label == 'Monthly rent' ? colors.primary : null,
                    ),
                  ),
                ],
              ),
            if (active && future)
              Text(
                'This tenancy can end on or after the move-in date.',
                style: theme.textTheme.bodySmall,
              ),
            if (active && !future)
              if (ending == r)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.errorContainer.withValues(alpha: .3),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 8,
                    children: [
                      Text(
                        'End tenancy today?',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: colors.error,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        "This ends ${r['renter_username']}'s stay at ${r['property_name']} and releases ${r['room_label']}.",
                      ),
                      const Text(
                        'Rental history is kept. You cannot undo this here.',
                      ),
                      if (notice.isNotEmpty) Text(notice),
                      Wrap(
                        alignment: WrapAlignment.end,
                        children: [
                          TextButton(
                            onPressed: back,
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: theme.colorScheme.error,
                              foregroundColor: theme.colorScheme.onError,
                            ),
                            onPressed: () => save(),
                            child: const Text('Confirm end'),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: colors.error,
                    ),
                    onPressed: () => setState(() {
                      ending = r;
                      notice = '';
                    }),
                    icon: const Icon(Icons.event_busy),
                    label: const Text('End tenancy'),
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget records() {
    final q = search.text.trim().toLowerCase();
    final visible = rows
        .where(
          (r) =>
              (filter == 'All' || r['status'] == filter.toLowerCase()) &&
              "${r['renter_username']} ${r['property_name']} ${r['room_label']}"
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView.builder(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        itemCount: visible.length + 1,
        itemBuilder: (_, i) {
          if (i > 0) return record(visible[i - 1]);
          final theme = Theme.of(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              const RenterIntro(
                title: 'Tenant Management',
                subtitle: 'Assign rooms and review current and past tenancies.',
                art: _TenantArt(),
              ),
              if (notice.isNotEmpty && ending == null)
                Semantics(liveRegion: true, child: Text(notice)),
              Wrap(
                spacing: 6,
                children: [
                  for (final key in ['All', 'Active', 'Ended'])
                    ChoiceChip(
                      shape: const StadiumBorder(),
                      selectedColor: theme.colorScheme.primary,
                      labelStyle: TextStyle(
                        color: filter == key
                            ? theme.colorScheme.onPrimary
                            : theme.colorScheme.onSurface,
                      ),
                      showCheckmark: false,
                      label: Text(
                        "$key ${key == 'All' ? rows.length : rows.where((r) => r['status'] == key.toLowerCase()).length}",
                      ),
                      selected: filter == key,
                      onSelected: (_) => setState(() {
                        filter = key;
                        ending = null;
                      }),
                    ),
                ],
              ),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer.withValues(
                    alpha: .4,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.key_outlined,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Room assignments',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (ready.isEmpty)
                      const Text('No accepted inquiries ready for assignment.')
                    else
                      ExpansionTile(
                        shape: const Border(),
                        collapsedShape: const Border(),
                        tilePadding: EdgeInsets.zero,
                        title: Text('Ready to assign · ${ready.length}'),
                        children: [
                          for (final r in ready)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(r['renter_username']),
                              subtitle: Text(
                                "${r['property_name']} · Inquiry #${r['id']}",
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => setState(() {
                                assigning = r;
                                ending = null;
                                notice = '';
                              }),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Tenant records',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Text(
                    '${visible.length} of ${rows.length}',
                    style: theme.textTheme.labelMedium,
                  ),
                ],
              ),
              TextField(
                controller: search,
                onChanged: (_) => setState(() => ending = null),
                decoration: _input(context, Icons.search).copyWith(
                  suffixIcon: search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () => setState(() {
                            search.clear();
                            ending = null;
                          }),
                          icon: const Icon(Icons.close),
                        ),
                  hintText: 'Tenant, property or room',
                ),
              ),
              if (visible.isEmpty)
                Text(
                  rows.isEmpty ? 'No tenancies yet.' : 'No matching records.',
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final covered = OwnerAccess.of(context)?.covered ?? false;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !covered) back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: BackButton(onPressed: back),
          titleSpacing: 0,
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(assigning == null ? 'Tenants' : 'Assign room'),
          ),
          actions: [
            if (assigning == null)
              IconButton(
                tooltip: 'Refresh tenants',
                onPressed: busy ? null : reload,
                icon: const Icon(Icons.refresh),
              ),
            const OwnerSettingsButton(),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (busy) const LinearProgressIndicator(),
              Expanded(
                child: AbsorbPointer(
                  absorbing: busy,
                  child: failed
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (notice.isNotEmpty) Text(notice),
                              const Text('Could not verify tenant records.'),
                              TextButton(
                                onPressed: reload,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        )
                      : assigning != null
                      ? _Assignment(
                          row: assigning!,
                          records: rows,
                          notice: notice,
                          submit: (terms) => save(terms: terms),
                        )
                      : busy && rows.isEmpty
                      ? const SizedBox.shrink()
                      : records(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _today() => DateTime.now()
    .toUtc()
    .add(const Duration(hours: 8))
    .toIso8601String()
    .substring(0, 10);

class _Assignment extends StatefulWidget {
  const _Assignment({
    required this.row,
    required this.records,
    required this.submit,
    required this.notice,
  });
  final Map row;
  final List<Map> records;
  final String notice;
  final ValueChanged<Map<String, dynamic>> submit;
  @override
  State<_Assignment> createState() => _AssignmentState();
}

class _AssignmentState extends State<_Assignment> {
  final key = GlobalKey<FormState>();
  String room = '', rent = '', start = '';
  int day = 1;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Form(
      key: key,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          RenterIntro(
            title: widget.row['renter_username'],
            subtitle:
                "${widget.row['property_name']} \u00b7 Inquiry #${widget.row['id']}",
            art: const _TenantArt(),
          ),
          Text(
            'Room and rental terms',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          TextFormField(
            maxLength: 60,
            decoration: _input(
              context,
              Icons.meeting_room_outlined,
            ).copyWith(labelText: 'Room or unit'),
            validator: (value) {
              room = value!.trim().replaceAll(RegExp(r'\s+'), ' ');
              if (room.isEmpty) return 'Enter a room label.';
              if (widget.records.any(
                (r) =>
                    r['status'] == 'active' &&
                    r['property_id'] == widget.row['property_id'] &&
                    r['room_label'].toString().trim().toLowerCase() ==
                        room.toLowerCase(),
              )) {
                return 'This room is already assigned.';
              }
              return null;
            },
          ),
          TextFormField(
            initialValue: _today(),
            keyboardType: TextInputType.text,
            decoration: _input(
              context,
              Icons.calendar_today_outlined,
            ).copyWith(labelText: 'Move-in date', hintText: 'YYYY-MM-DD'),
            validator: (v) {
              start = v!.trim();
              final d = DateTime.tryParse(start);
              return d == null ||
                      d.year < 1 ||
                      d.toIso8601String().split('T').first != start
                  ? 'Use a valid YYYY-MM-DD date.'
                  : null;
            },
          ),
          TextFormField(
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _input(context, Icons.payments_outlined).copyWith(
              labelText: 'Monthly rent (PHP)',
              helperText: 'Leave blank to use the listing price.',
            ),
            validator: (v) {
              rent = v!.trim();
              return rent.isNotEmpty &&
                      (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(rent) ||
                          double.parse(rent) <= 0)
                  ? 'Enter positive rent with up to two decimals.'
                  : null;
            },
          ),
          DropdownButtonFormField<int>(
            isExpanded: true,
            initialValue: 1,
            decoration: _input(
              context,
              Icons.event_repeat,
            ).copyWith(labelText: 'Monthly due day'),
            items: [
              for (int i = 1; i <= 28; i++)
                DropdownMenuItem(value: i, child: Text('Day $i')),
            ],
            onChanged: (v) => day = v!,
          ),
          const Text(
            'Assigning reserves the room immediately, even for a future move-in. Rent charges are created separately.',
          ),
          if (widget.notice.isNotEmpty) Text(widget.notice),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) {
                widget.submit({
                  'inquiry_id': widget.row['id'],
                  'room_label': room,
                  'move_in_date': start,
                  'agreed_monthly_rent': rent.isEmpty ? null : rent,
                  'rent_due_day': day,
                });
              }
            },
            child: const Text('Assign tenant'),
          ),
        ],
      ),
    ),
  );
}

InputDecoration _input(BuildContext context, IconData icon) {
  final colors = Theme.of(context).colorScheme;
  return InputDecoration(
    prefixIcon: Icon(icon, size: 20),
    prefixIconColor: colors.primary,
    filled: true,
    fillColor: colors.surfaceContainerLowest,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide(color: colors.outlineVariant),
    ),
    helperMaxLines: 4,
    errorMaxLines: 4,
  );
}

class _TenantArt extends StatelessWidget {
  const _TenantArt();
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: MediaQuery.sizeOf(context).width < 360 ? 72 : 92,
        child: FittedBox(
          child: SizedBox.square(
            dimension: 96,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircleAvatar(
                  radius: 43,
                  backgroundColor: colors.primary.withValues(alpha: .1),
                ),
                Positioned(
                  top: 4,
                  right: 6,
                  child: Icon(
                    Icons.home_outlined,
                    size: 72,
                    color: colors.primary,
                  ),
                ),
                Positioned(
                  bottom: 6,
                  left: 0,
                  child: CircleAvatar(
                    radius: 23,
                    backgroundColor: colors.surface,
                    foregroundColor: colors.primary,
                    child: const Icon(Icons.people_alt, size: 34),
                  ),
                ),
                Positioned(
                  bottom: 8,
                  right: 4,
                  child: CircleAvatar(
                    radius: 16,
                    backgroundColor: colors.primary,
                    foregroundColor: colors.onPrimary,
                    child: const Icon(Icons.key, size: 22),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
