import 'package:dio/dio.dart';

import 'properties.dart';
import 'tenants.dart';
import 'rent_records.dart';
import '../renter/inbox.dart';

import 'package:flutter/material.dart';

import '../../core/network/api.dart';
import '../renter/feed.dart';
import '../renter/overview.dart';
import '../workspace/workspace_header.dart';
import 'owner_access.dart';

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum _Page { home, properties, inquiries, tenants, rent, notices }

class OwnerDashboard extends StatefulWidget {
  const OwnerDashboard({
    super.key,
    required this.api,
    required this.name,
    required this.session,
    required this.expired,
  });
  final DormoraApi api;
  final String name;
  final Widget session;
  final VoidCallback expired;
  @override
  State<OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<OwnerDashboard> {
  _Page page = _Page.home;
  bool account = false, loading = false, partial = false;
  int? thread;
  final inbox = GlobalKey<InboxState>();
  final propertiesKey = GlobalKey<OwnerPropertiesState>();
  final tenantsKey = GlobalKey<OwnerTenantsState>();
  final rentKey = GlobalKey<OwnerRentRecordsState>();

  // Keep unfinished forms mounted, but let ordinary lists reload on return.
  bool retain(_Page tab) => switch (tab) {
    _Page.properties => propertiesKey.currentState?.keepOnTabChange ?? false,
    _Page.tenants => tenantsKey.currentState?.keepOnTabChange ?? false,
    _Page.rent => rentKey.currentState?.keepOnTabChange ?? false,
    _Page.inquiries =>
      inbox.currentState?.sending == true ||
          inbox.currentState?.reply.text.isNotEmpty == true,
    _ => false,
  };
  final storage = const FlutterSecureStorage();
  String get readKey => 'dormora.owner.read.${widget.name}';
  final read = <String>{};
  List<Notice> notices = [];
  int get unread => notices.where((n) => !read.contains(n.id)).length;

  void open(_Page next, {int? inquiry}) {
    FocusScope.of(context).unfocus();
    setState(() {
      account = false;
      page = next;
      if (next == _Page.inquiries) thread = inquiry;
    });
    if (next == _Page.notices) load();
  }

  void settings() {
    FocusScope.of(context).unfocus();
    setState(() => account = true);
  }

  void home() => open(_Page.home);
  void backFromInbox() {
    if (!account && inbox.currentState?.back() != true) home();
  }

  Future<void> mark(Iterable<Notice> items) async {
    setState(() => read.addAll(items.map((n) => n.id)));
    try {
      await storage.write(
        key: readKey,
        value: jsonEncode(
          read.skip(read.length > 500 ? read.length - 500 : 0).toList(),
        ),
      );
    } on Exception {
      if (mounted) setState(() => partial = true);
    }
  }

  Map? summary;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (loading) return;
    setState(() => loading = true);
    bool missing = false, expired = false;
    Future<T?> attempt<T>(Future<T> Function() fetch) async {
      try {
        return await fetch();
      } on DioException catch (e) {
        if (mounted && !expired && e.response?.statusCode == 401) {
          expired = true;
          widget.expired();
        }
      } on Exception {
        // Retain other sources when one is offline or malformed.
      } on TypeError {
        // Unexpected record shape.
      }
      missing = true;
      return null;
    }

    try {
      final (_, requests, charges, saved) = await (
        attempt(widget.api.dashboardSummary).then((response) {
          if (!mounted || expired) return;
          final data = response?['summary'];
          setState(() {
            summary = data is Map && data['role'] == 'property_owner'
                ? data
                : null;
          });
        }),
        attempt(
          () async => ((await widget.api.ownerInquiries())['inquiries'] as List)
              .whereType<Map>()
              .toList(),
        ),
        attempt(widget.api.ownerRentRecords),
        attempt(
          () async =>
              (jsonDecode(await storage.read(key: readKey) ?? '[]') as List)
                  .whereType<String>()
                  .toSet(),
        ),
      ).wait;
      if (!mounted || expired) return;
      final recent = [...?requests]
        ..sort(
          (a, b) =>
              timestamp(b['created_at']).compareTo(timestamp(a['created_at'])),
        );
      final threads = <int, List<Map>>{};
      await Future.wait(
        recent.take(8).map((row) async {
          final id = row['id'];
          if (id is! int || id <= 0) return;
          final messages = await attempt(
            () async =>
                ((await widget.api.renterData(
                          'rental-inquiries/$id/messages',
                        ))['messages']
                        as List)
                    .whereType<Map>()
                    .toList(),
          );
          if (messages != null) threads[id] = messages;
        }),
      );
      if (!mounted || expired) return;
      setState(() {
        partial = missing;
        read.addAll(saved ?? {});
        notices = buildFeed(
          recent.where((r) => r['id'] is int).toList(),
          charges ?? [],
          threads,
          DateTime.now(),
          owner: true,
        );
      });
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  ColorScheme get colors => Theme.of(context).colorScheme;
  TextTheme get text => Theme.of(context).textTheme;

  Widget panel(List<Widget> children) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: colors.outlineVariant.withValues(alpha: .55)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisAlignment: MainAxisAlignment.center,
      children: children,
    ),
  );

  Widget stat(String label, dynamic value, IconData icon, Color tone) =>
      RenterTile(
        label: label,
        value: value?.toString() ?? '\u2014',
        icon: icon,
        tone: tone,
      );
  Widget metrics(Map s) {
    final dark = colors.brightness == Brightness.dark;
    final cards = [
      stat(
        'Total listings',
        s['total_listings'],
        Icons.apartment,
        dark ? Colors.lightBlueAccent : Colors.blue.shade800,
      ),
      stat(
        'Available rooms',
        s['available_rooms'],
        Icons.meeting_room_outlined,
        colors.primary,
      ),
      stat(
        'Assigned rooms',
        s['assigned_rooms'],
        Icons.people_outline,
        dark ? Colors.amber.shade200 : Colors.orange.shade900,
      ),
      stat(
        'Rent charges',
        s['rent_charge_count'],
        Icons.credit_card,
        dark ? Colors.deepPurple.shade200 : Colors.deepPurple,
      ),
    ];
    return OverviewGrid(items: cards);
  }

  Widget line(String label, dynamic value, {Color? dot, Color? tone}) => Row(
    children: [
      if (dot != null) ...[
        Icon(Icons.circle, size: 10, color: dot),
        const SizedBox(width: 8),
      ],
      Expanded(child: Text(label)),
      Flexible(
        child: Text(
          value?.toString() ?? '—',
          style: text.titleMedium?.copyWith(
            color: tone,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    ],
  );

  Widget allocation(Map s) {
    final total = s['total_rooms'],
        assigned = s['assigned_rooms'],
        available = s['available_rooms'];
    final valid =
        total is int &&
        total > 0 &&
        assigned is int &&
        available is int &&
        assigned >= 0 &&
        available >= 0 &&
        assigned + available == total;
    final amber = colors.brightness == Brightness.dark
        ? Colors.amber.shade200
        : Colors.orange.shade800;
    final legend = Column(
      spacing: 10,
      children: [
        line('Assigned', assigned, dot: amber),
        line('Available', available, dot: colors.primary),
        const Divider(height: 1),
        line('Active tenants', s['active_tenants']),
      ],
    );
    return panel([
      Text('Room allocation', style: text.titleLarge),
      const SizedBox(height: 18),
      if (valid)
        LayoutBuilder(
          builder: (_, box) {
            final ring = SizedBox.square(
              dimension: 106,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(6),
                    child: CircularProgressIndicator(
                      value: assigned / total,
                      strokeWidth: 11,
                      color: amber,
                      backgroundColor: colors.primary,
                      semanticsLabel: 'Assigned rooms',
                    ),
                  ),
                  Center(
                    child: FittedBox(
                      child: Column(
                        children: [
                          Text('$total', style: text.headlineSmall),
                          Text('Total rooms', style: text.labelSmall),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
            if (box.maxWidth < 290 ||
                MediaQuery.textScalerOf(context).scale(16) > 19) {
              return Column(spacing: 18, children: [ring, legend]);
            }
            return Row(
              spacing: 18,
              children: [
                ring,
                Expanded(child: legend),
              ],
            );
          },
        )
      else ...[
        line('Total rooms', total),
        const SizedBox(height: 10),
        legend,
      ],
      const SizedBox(height: 14),
      Text(
        total == 0
            ? 'No rooms listed yet.'
            : 'Assigned rooms include future move-ins.',
        style: text.bodySmall,
      ),
    ]);
  }

  Widget overview(Map s) {
    final overdue = s['overdue_charge_count'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Text(
          'Overview',
          style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        metrics(s),
        allocation(s),
        panel([
          Text('Rent overview', style: text.titleLarge),
          const SizedBox(height: 12),
          line('Outstanding rent', peso(s['outstanding_balance'])),
          const Divider(height: 24),
          line(
            'Overdue charges',
            overdue,
            tone: overdue is int && overdue > 0 ? colors.error : null,
          ),
        ]),
      ],
    );
  }

  Widget workspace(_Page tab, bool covered) => tab == _Page.rent
      ? OwnerRentRecords(
          key: rentKey,
          api: widget.api,
          expired: widget.expired,
          changed: load,
          back: home,
        )
      : tab == _Page.tenants
      ? OwnerTenants(
          key: tenantsKey,
          api: widget.api,
          expired: widget.expired,
          changed: load,
          back: home,
        )
      : tab == _Page.inquiries
      ? PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && !covered) backFromInbox();
          },
          child: Scaffold(
            appBar: AppBar(
              leading: BackButton(onPressed: backFromInbox),
              titleSpacing: 0,
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Rental Inquiries'),
              ),
              actions: [
                IconButton(
                  tooltip: 'Refresh inquiries',
                  onPressed: () => inbox.currentState?.refresh(),
                  icon: const Icon(Icons.refresh),
                ),
                const OwnerSettingsButton(),
              ],
            ),
            body: SafeArea(
              child: Inbox(
                key: inbox,
                initial: thread,
                owner: true,
                api: widget.api,
                expired: widget.expired,
                changed: load,
              ),
            ),
          ),
        )
      : tab == _Page.properties
      ? OwnerProperties(
          key: propertiesKey,
          api: widget.api,
          expired: widget.expired,
          changed: load,
          back: home,
        )
      : tab == _Page.notices
      ? updates()
      : dashboard();

  void openNotice(Notice notice) {
    final tab = notice.page == PageId.inquiries ? _Page.inquiries : _Page.rent;
    final sameThread =
        tab == _Page.inquiries &&
        inbox.currentState?.target == notice.inquiryId;
    if (retain(tab) && !sameThread) {
      // Don't treat an unrelated draft as the opened notification.
      open(tab);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Returned to your draft. Finish or close it, then reopen the notification.',
          ),
        ),
      );
      return;
    }
    mark([notice]);
    open(tab, inquiry: notice.inquiryId);
    if (sameThread) inbox.currentState?.refresh();
  }

  Widget updates() => Scaffold(
    appBar: WorkspaceHeader(
      title: 'Notifications',
      back: home,
      settings: settings,
      name: widget.name,
      refresh: loading ? null : load,
    ),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (loading) const LinearProgressIndicator(),
            if (!loading || notices.isNotEmpty)
              NoticeSummary(
                unread: unread,
                partial: partial,
                onRead: () => mark(notices),
              ),
            if (partial)
              const Text('Some updates may be missing. Pull down to retry.'),
            if (!partial && !loading && notices.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No new inquiries, replies or rent reminders.'),
              ),
            for (final n in notices)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: NoticeTile(
                  notice: n,
                  unread: !read.contains(n.id),
                  onTap: () => openNotice(n),
                ),
              ),
          ],
        ),
      ),
    ),
  );

  Widget dashboard() => Scaffold(
    appBar: WorkspaceHeader(
      title: 'Dashboard',
      name: widget.name,
      settings: settings,
      notifications: () => open(_Page.notices),
      unread: unread,
      refresh: loading ? null : load,
    ),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            WorkspaceHero(
              title: 'Welcome back, ${widget.name}!',
              subtitle: 'Property owner workspace',
              image: 'renter-home.png',
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => open(_Page.properties),
              icon: const Icon(Icons.apartment),
              label: const Text('Manage properties'),
            ),
            const SizedBox(height: 12),
            if (loading) const LinearProgressIndicator(),
            if (summary != null)
              overview(summary!)
            else if (!loading)
              panel([
                const Text('Could not load your property overview.'),
                TextButton(onPressed: load, child: const Text('Retry')),
              ]),
            const SizedBox(height: 16),
            Text(
              'Quick actions',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            OverviewGrid(
              items: [
                for (final (destination, label, icon) in const [
                  (_Page.properties, 'My properties', Icons.apartment),
                  (_Page.inquiries, 'Rental inquiries', Icons.forum_outlined),
                  (_Page.tenants, 'Manage tenants', Icons.people_outline),
                  (_Page.rent, 'Rent records', Icons.credit_card),
                ])
                  RenterTile(
                    label: label,
                    icon: icon,
                    tone: colors.primary,
                    onTap: () => open(destination),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  static const tabs = [
    _Page.home,
    _Page.properties,
    _Page.inquiries,
    _Page.tenants,
    _Page.rent,
  ];
  Widget navigation() => NavigationBar(
    selectedIndex: account
        ? tabs.length
        : page == _Page.notices
        ? 0
        : tabs.indexOf(page),
    labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
    onDestinationSelected: (i) {
      if (i == tabs.length) {
        settings();
        return;
      }
      open(tabs[i]);
    },
    destinations: const [
      NavigationDestination(
        icon: Icon(Icons.dashboard_outlined),
        label: 'Home',
      ),
      NavigationDestination(icon: Icon(Icons.apartment), label: 'Properties'),
      NavigationDestination(
        icon: Icon(Icons.inbox_outlined),
        label: 'Inquiries',
      ),
      NavigationDestination(icon: Icon(Icons.people_outline), label: 'Tenants'),
      NavigationDestination(
        icon: Icon(Icons.receipt_long_outlined),
        label: 'Rent',
        tooltip: 'Rent Records',
      ),
      NavigationDestination(icon: Icon(Icons.person_outline), label: 'Account'),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final covered = account;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (covered) {
          setState(() => account = false);
        } else if (page == _Page.notices) {
          home();
        }
      },
      child: Scaffold(
        bottomNavigationBar: navigation(),
        body: Stack(
          children: [
            for (final tab in _Page.values)
              if (tab == page || retain(tab))
                ownerPage(tab, covered || tab != page),
            if (covered)
              Scaffold(
                appBar: WorkspaceHeader(
                  title: 'Settings',
                  back: () => setState(() => account = false),
                ),
                body: SafeArea(child: widget.session),
              ),
          ],
        ),
      ),
    );
  }

  Widget ownerPage(_Page tab, bool hidden) => OwnerAccess(
    key: ValueKey(tab),
    settings: settings,
    covered: hidden,
    child: ExcludeFocus(
      excluding: hidden,
      child: Offstage(
        offstage: hidden,
        child: TickerMode(enabled: !hidden, child: workspace(tab, hidden)),
      ),
    ),
  );
}
