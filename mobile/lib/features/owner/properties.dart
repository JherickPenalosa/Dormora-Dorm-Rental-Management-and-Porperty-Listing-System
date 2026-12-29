import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'owner_access.dart';
import '../workspace/workspace_header.dart';

import '../../core/network/api.dart';
import '../renter/feed.dart' show peso;
import 'property_form.dart';

class OwnerProperties extends StatefulWidget {
  const OwnerProperties({
    super.key,
    required this.api,
    required this.expired,
    required this.changed,
    required this.back,
  });
  final DormoraApi api;
  final VoidCallback expired, changed, back;
  @override
  State<OwnerProperties> createState() => OwnerPropertiesState();
}

class OwnerPropertiesState extends State<OwnerProperties> {
  bool get keepOnTabChange => form || saving;
  final search = TextEditingController();
  final covers = <String, Future<Uint8List>>{};
  List<Map>? records;
  Map? editing;
  bool form = false, loading = false, saving = false;
  int? confirm;
  String filter = 'all', notice = '';
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void back() {
    if (saving) return;
    if (form || confirm != null) {
      setState(() {
        form = false;
        confirm = null;
      });
    } else {
      widget.back();
    }
  }

  bool expired(Object e) {
    if (e is DioException && e.response?.statusCode == 401) {
      if (mounted) widget.expired();
      return true;
    }
    return false;
  }

  Future<void> load() async {
    if (loading) return;
    setState(() {
      loading = true;
      confirm = null;
    });
    List<Map>? data;
    try {
      data = await widget.api.ownerProperties();
    } catch (e) {
      expired(e);
    }
    if (mounted) {
      setState(() {
        records = data;
        loading = false;
        covers.clear();
      });
    }
  }

  Future<Uint8List> cover(String url) async {
    try {
      return await widget.api.ownerPhoto(url);
    } catch (e) {
      expired(e);
      rethrow;
    }
  }

  void start(Map? row) => setState(() {
    editing = row;
    notice = '';
    confirm = null;
    form = true;
  });
  Future<String?> submit(Future<void> Function() action, String success) async {
    if (saving) return 'Save in progress.';
    setState(() => saving = true);
    try {
      await action();
    } catch (e) {
      if (!mounted || expired(e)) return null;
      final code = e is DioException ? e.response?.statusCode : null;
      if (code != null && code >= 400 && code < 500) {
        final data = (e as DioException).response?.data;
        if (code == 400 && data is Map && data['detail'] is String) {
          return data['detail'];
        }
        return 'Request declined. Review your listing and try again.';
      }
      success = 'Update unconfirmed. Check your listings before trying again.';
    } finally {
      if (mounted) setState(() => saving = false);
    }
    if (!mounted) return null;
    setState(() {
      notice = success;
      form = false;
      filter = 'all';
      search.clear();
    });
    widget.changed();
    await load();
    return null;
  }

  Widget listing(Map row) {
    final url = row['cover_photo_url'];
    final state = row['status'];
    final total = row['total_rooms'] as int,
        available = row['available_rooms'] as int;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tone = state == 'published'
        ? colors.primary
        : state == 'draft'
        ? (theme.brightness == Brightness.dark
              ? Colors.amber.shade200
              : Colors.brown.shade800)
        : colors.onSurfaceVariant;
    final fallback = ColoredBox(
      color: theme.colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.apartment, size: 48)),
    );
    return Card(
      elevation: 0,
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              SizedBox(
                width: double.infinity,
                height: 172,
                child: url is String
                    ? FutureBuilder<Uint8List>(
                        key: ValueKey(url),
                        future: covers.putIfAbsent(url, () => cover(url)),
                        builder: (_, snap) => snap.hasData
                            ? Image.memory(
                                snap.data!,
                                cacheWidth: 900,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) => fallback,
                              )
                            : fallback,
                      )
                    : fallback,
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Text(
                    '$state'.toUpperCase(),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: tone,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 9,
              children: [
                Text(
                  row['name'],
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      color: colors.primary,
                      size: 19,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        row['address'],
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
                Text(
                  "${peso(row['monthly_rent'])} / month",
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text('$available of $total rooms available'),
                LinearProgressIndicator(
                  minHeight: 7,
                  borderRadius: BorderRadius.circular(8),
                  value: total > 0 ? (available / total).clamp(0, 1) : 0,
                  semanticsLabel: 'Room availability',
                ),
                if (state == 'draft' || state == 'published')
                  const Divider(height: 16),
                if (confirm == row['id']) ...[
                  const Text(
                    'Publish this listing so renters can discover it?',
                  ),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: saving
                            ? null
                            : () => setState(() => confirm = null),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: saving
                            ? null
                            : () async {
                                final error = await submit(
                                  () => widget.api.publishProperty(row['id']),
                                  'Property published.',
                                );
                                if (mounted && error != null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text(error)),
                                  );
                                }
                              },
                        child: const Text('Confirm publish'),
                      ),
                    ],
                  ),
                ] else if (state == 'draft' || state == 'published')
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => start(row),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit'),
                      ),
                      if (state == 'draft')
                        FilledButton(
                          onPressed: () => setState(() => confirm = row['id']),
                          child: const Text('Publish'),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = search.text.trim().toLowerCase();
    final rows =
        records
            ?.where(
              (r) =>
                  (filter == 'all' || filter == r['status']) &&
                  "${r['name']} ${r['address']}".toLowerCase().contains(q),
            )
            .toList() ??
        [];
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
            child: Text(
              form
                  ? (editing == null ? 'Add property' : 'Edit property')
                  : 'My Properties',
            ),
          ),
          actions: [
            if (!form)
              IconButton(
                tooltip: 'Refresh properties',
                onPressed: loading || saving ? null : load,
                icon: const Icon(Icons.refresh),
              ),
            const OwnerSettingsButton(),
          ],
        ),
        body: SafeArea(
          child: form
              ? PropertyForm(
                  row: editing,
                  saving: saving,
                  cancel: back,
                  save: (fields, photos) => submit(
                    () =>
                        widget.api.saveProperty(editing?['id'], fields, photos),
                    editing == null
                        ? 'Draft saved. Publish when ready.'
                        : 'Property updated.',
                  ),
                )
              : AbsorbPointer(
                  absorbing: saving || loading,
                  child: RefreshIndicator(
                    onRefresh: load,
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      itemCount: 1 + rows.length,
                      itemBuilder: (_, i) {
                        if (i > 0) return listing(rows[i - 1]);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 12,
                          children: [
                            const WorkspaceHero(
                              title: 'Your property portfolio',
                              subtitle: 'Manage listings, monthly rent, and room availability.',
                              image: 'dorm-discovery.png',
                            ),
                            if (loading || saving)
                              const LinearProgressIndicator(),
                            if (notice.isNotEmpty)
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  notice,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                            if (records == null && !loading) ...[
                              const Text('Could not load properties.'),
                              OutlinedButton(
                                onPressed: load,
                                child: const Text('Retry'),
                              ),
                            ],
                            if (records != null) ...[
                              FilledButton.icon(
                                onPressed: () => start(null),
                                icon: const Icon(Icons.add),
                                label: const Text('Add property'),
                              ),
                              _PortfolioTotals(records!),
                              Text(
                                'Property listings (${rows.length})',
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                              TextField(
                                controller: search,
                                onChanged: (_) =>
                                    setState(() => confirm = null),
                                decoration: InputDecoration(
                                  filled: true,
                                  fillColor: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerLowest,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  prefixIcon: const Icon(Icons.search),
                                  suffixIcon: search.text.isEmpty
                                      ? null
                                      : IconButton(
                                          tooltip: 'Clear search',
                                          icon: const Icon(Icons.close),
                                          onPressed: () => setState(() {
                                            search.clear();
                                            confirm = null;
                                          }),
                                        ),
                                  labelText: 'Search name or address',
                                ),
                              ),
                              Wrap(
                                spacing: 6,
                                children: [
                                  for (final key in [
                                    'all',
                                    'draft',
                                    'published',
                                    'archived',
                                  ])
                                    ChoiceChip(
                                      shape: const StadiumBorder(),
                                      selectedColor: Theme.of(context)
                                          .colorScheme
                                          .primary,
                                      labelStyle: TextStyle(
                                        color: key == filter
                                            ? Theme.of(context)
                                                  .colorScheme
                                                  .onPrimary
                                            : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                      ),
                                      showCheckmark: false,
                                      label: Text(
                                        key[0].toUpperCase() + key.substring(1),
                                      ),
                                      selected: key == filter,
                                      onSelected: (_) => setState(() {
                                        filter = key;
                                        confirm = null;
                                      }),
                                    ),
                                ],
                              ),
                              if (rows.isEmpty)
                                Text(
                                  records!.isEmpty
                                      ? 'Your first property will appear here.'
                                      : 'No matching properties.',
                                ),
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class _PortfolioTotals extends StatelessWidget {
  const _PortfolioTotals(this.records);
  final List<Map> records;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    int sum(String field) =>
        records.fold<int>(0, (n, r) => n + (r[field] as int));
    return LayoutBuilder(
      builder: (_, box) {
        final stacked =
            box.maxWidth < 280 ||
            MediaQuery.textScalerOf(context).scale(16) > 20;
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLowest,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Flex(
            direction: stacked ? Axis.vertical : Axis.horizontal,
            crossAxisAlignment: stacked
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.start,
            spacing: 8,
            children: [
              for (final (label, count, icon, tone) in [
                (
                  'Listings',
                  records.length,
                  Icons.apartment,
                  theme.brightness == Brightness.dark
                      ? Colors.lightBlueAccent
                      : Colors.blue.shade800,
                ),
                (
                  'Total rooms',
                  sum('total_rooms'),
                  Icons.meeting_room_outlined,
                  theme.brightness == Brightness.dark
                      ? Colors.amber
                      : Colors.orange.shade900,
                ),
                (
                  'Available',
                  sum('available_rooms'),
                  Icons.check_circle_outline,
                  colors.primary,
                ),
              ])
                if (stacked)
                  Row(
                    spacing: 8,
                    children: [
                      Icon(icon, color: tone, size: 19),
                      Expanded(child: Text(label)),
                      Flexible(
                        child: Text(
                          '$count',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  )
                else
                  Expanded(
                    child: Column(
                      children: [
                        Icon(icon, color: tone, size: 21),
                        Text(
                          '$count',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelMedium,
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}
