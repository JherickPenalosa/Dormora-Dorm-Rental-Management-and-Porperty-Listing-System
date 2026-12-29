import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/network/api.dart';
import '../renter/feed.dart' show peso;
import '../workspace/workspace_header.dart';
part 'security.dart';
part 'audit.dart';
part 'users.dart';
part 'listings.dart';
part 'directory_search.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({
    super.key,
    required this.api,
    required this.session,
    this.name = 'Admin',
    required this.expired,
  });
  final DormoraApi api;
  final Widget session;
  final String name;
  final VoidCallback expired;
  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int index = 0;
  bool settings = false;
  void select(int tab) => setState(() {
    settings = tab == 4;
    if (!settings) index = tab;
  });
  void back() => select(settings ? index : 0);
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) back();
    },
    child: Scaffold(
      appBar: WorkspaceHeader(
        title: settings
            ? 'Settings'
            : const [
                'Admin workspace',
                'Audit events',
                'User directory',
                'Dorm listings',
              ][index],
        name: widget.name,
        back: settings || index != 0 ? back : null,
        settings: settings ? null : () => select(4),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: settings,
            child: Offstage(
              offstage: settings,
              child: _Report(
                key: ValueKey(index),
                visible: !settings,
                view: AdminView.values[index],
                api: widget.api,
                expired: widget.expired,
              ),
            ),
          ),
          if (settings) widget.session,
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: settings ? 4 : index,
        onDestinationSelected: select,
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            label: 'Security',
          ),
          NavigationDestination(icon: Icon(Icons.history), label: 'Events'),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Users',
          ),
          NavigationDestination(icon: Icon(Icons.apartment), label: 'Listings'),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Settings',
          ),
        ],
      ),
    ),
  );
}

class _Report extends StatefulWidget {
  const _Report({
    super.key,
    required this.view,
    required this.visible,
    required this.api,
    required this.expired,
  });
  final AdminView view;
  final bool visible;
  final DormoraApi api;
  final VoidCallback expired;
  @override
  State<_Report> createState() => _ReportState();
}

class _ReportState extends State<_Report> {
  Timer? timer;
  final directorySearch = TextEditingController();
  final eventType = TextEditingController();
  Map? data;
  bool busy = false;
  String error = '';
  int page = 1, version = 0;
  Map<String, String> applied = {}, draft = {};
  AdminView get view => widget.view;
  bool get users => view == AdminView.users;
  bool get audit => view == AdminView.events;
  bool get security => view == AdminView.security;
  String get field => users ? 'role' : 'status';
  @override
  void initState() {
    super.initState();
    load();
    if (security) {
      timer = Timer.periodic(const Duration(minutes: 1), (_) {
        if (widget.visible &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          load();
        }
      });
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    directorySearch.dispose();
    eventType.dispose();
    super.dispose();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
      if (!security) data = null;
    });
    try {
      final result = await widget.api.adminData(view, {
        if (!security && !audit) ...{
          'page': '$page',
          'page_size': '20',
          field: 'all',
        },
        ...applied,
      });
      if (!mounted) return;
      if (security) {
        if (result['window_hours'] != 24 ||
            result['summary'] is! Map ||
            result['event_counts'] is! List ||
            DateTime.tryParse("${result['generated_at']}") == null) {
          throw const FormatException();
        }
      } else if (audit) {
        if (result['events'] is! List || result['events'].length > 50) {
          throw const FormatException();
        }
      } else if (result['role'] != 'admin' ||
          result['pagination'] is! Map ||
          result['summary'] is! Map ||
          result[users ? 'users' : 'properties'] is! List) {
        throw const FormatException();
      }
      data = result;
    } catch (e) {
      if (!mounted) return;
      final code = e is DioException ? e.response?.statusCode : null;
      if (code == 401 || code == 403) {
        data = null;
        timer?.cancel();
        widget.expired();
        return;
      }
      error = code == 422 || code == 400
          ? 'Check the filters and date range.'
          : data == null
          ? 'Unable to load data. Try again.'
          : 'Refresh failed. Showing the previous report.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void apply() {
    final query = <String, String>{};
    for (final entry in draft.entries) {
      var value = entry.value.trim();
      if (value.isEmpty) continue;
      if (entry.key.endsWith('_at')) {
        final d = DateTime.tryParse('${value.replaceAll(' ', 'T')}:00Z');
        if (d == null || DateFormat('yyyy-MM-dd HH:mm').format(d) != value) {
          setState(() => error = 'Use YYYY-MM-DD HH:mm in Philippine time.');
          return;
        }
        value = "${value.replaceAll(' ', 'T')}:00+08:00";
      }
      query[entry.key] = entry.key == 'event_type'
          ? value.toUpperCase()
          : value;
    }
    if (query.containsKey('start_at') &&
        query.containsKey('end_at') &&
        query['start_at']!.compareTo(query['end_at']!) >= 0) {
      setState(() => error = 'End time must follow start time.');
      return;
    }
    if (audit) {
      FocusScope.of(context).unfocus();
      version++;
    }
    applied = query;
    page = 1;
    load();
  }

  Widget input(String key, String label) => TextFormField(
    initialValue: draft[key],
    decoration: InputDecoration(labelText: label),
    onChanged: (v) => draft[key] = v,
  );
  Widget auditFilters() => Card(
    child: ExpansionTile(
      key: ValueKey(version),
      leading: const Icon(Icons.tune),
      shape: const Border(),
      collapsedShape: const Border(),
      title: Text(
        applied.isEmpty
            ? 'Search and filter'
            : 'Filters applied · ${applied.length}',
      ),
      childrenPadding: const EdgeInsets.all(12),
      children: [
        Column(
          spacing: 12,
          children: [
            TextFormField(
              controller: eventType,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Event type',
                hintText: 'All events',
                suffixIcon: PopupMenuButton<String>(
                  tooltip: 'Choose event type',
                  icon: const Icon(Icons.expand_more),
                  onSelected: (type) {
                    eventType.text = type;
                    draft['event_type'] = type;
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: '', child: Text('All events')),
                    for (final entry in _auditLabels.entries)
                      PopupMenuItem(value: entry.key, child: Text(entry.value)),
                  ],
                ),
              ),
              onChanged: (v) => draft['event_type'] = v,
            ),
            input('username', 'Username contains'),
            input('ip_address', 'Exact IP address'),
            const Text(
              'Philippine time · YYYY-MM-DD HH:mm\nChoose dates within the last 30 days. Leave both blank for the last 24 hours.',
            ),
            input('start_at', 'Start'),
            input('end_at', 'End'),
            Wrap(
              children: [
                FilledButton(
                  onPressed: busy ? null : apply,
                  child: const Text('Apply filters'),
                ),
                TextButton(
                  onPressed: busy
                      ? null
                      : () {
                          version++;
                          eventType.clear();
                          draft = {};
                          apply();
                        },
                  child: const Text('Clear'),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  );
  List<Widget> directory(Map d) {
    final pages = d['pagination']['total_pages'] as int;
    return [
      if (users)
        ..._userResults(context, d)
      else
        ..._listingResults(context, d),
      if (pages > 1)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              tooltip: 'Previous',
              onPressed: page > 1
                  ? () {
                      page--;
                      load();
                    }
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Flexible(child: Text('Page $page of $pages')),
            IconButton(
              tooltip: 'Next',
              onPressed: page < pages
                  ? () {
                      page++;
                      load();
                    }
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: RefreshIndicator(
      onRefresh: load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(14),
        children: [
          if (view == AdminView.listings)
            const WorkspaceHero(
              title: 'Properties',
              subtitle: 'Rent and availability',
              image: 'dorm-discovery.png',
            ),
          if (users)
            const WorkspaceHero(
              title: 'Accounts',
              subtitle: 'Renters and owners',
              image: 'privacy-illustration.png',
            ),
          if (audit)
            const WorkspaceHero(
              title: 'Audit trail',
              subtitle: 'Review account access and sign-in activity.',
              image: 'privacy-illustration.png',
            ),
          if (security)
            const WorkspaceHero(
              title: 'Security overview',
              subtitle: 'Sign-ins and access restrictions',
              image: 'privacy-illustration.png',
            ),
          Row(
            children: [
              Icon(
                Icons.shield_outlined,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  security ? 'Last 24 hours' : 'Read only',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Refresh report',
                onPressed: busy ? null : load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (audit)
            auditFilters()
          else if (!security)
            _DirectorySearch(
              users: users,
              search: directorySearch,
              hasSearch: applied.containsKey('search'),
              busy: busy,
              selected: applied[field] ?? 'all',
              onSearch: (search, selection) {
                FocusScope.of(context).unfocus();
                draft = {'search': search, field: selection};
                apply();
              },
            ),
          if (busy) const LinearProgressIndicator(),
          if (error.isNotEmpty)
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (data != null) ...[
            if (security)
              SecurityReport(data!)
            else if (audit)
              ..._auditEvents(context, data!)
            else
              ...directory(data!),
          ],
        ],
      ),
    ),
  );
}
