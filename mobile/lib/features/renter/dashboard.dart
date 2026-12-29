import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/network/api.dart';
import 'feed.dart';
import 'overview.dart';
import 'renter_intro.dart';
import '../workspace/workspace_header.dart';
import 'discovery.dart';
import 'inbox.dart';
import 'rent_payments.dart';
import 'payment_history.dart';
import 'payment_widgets.dart';

class RenterDashboard extends StatefulWidget {
  const RenterDashboard({
    super.key,
    required this.name,
    required this.api,
    required this.session,
    required this.expired,
  });
  final String name;
  final DormoraApi api;
  final Widget session;
  final VoidCallback expired;
  @override
  State<RenterDashboard> createState() => _RenterDashboardState();
}

class _RenterDashboardState extends State<RenterDashboard> {
  static const titles = [
    'Dashboard',
    'Discover Dorms',
    'My Inquiries',
    'My Rental',
    'Rent Payments',
    'Payment History',
    'Notifications',
    'Renter workspace',
  ];
  static const icons = [
    Icons.dashboard_outlined,
    Icons.search,
    Icons.inbox_outlined,
    Icons.meeting_room_outlined,
    Icons.wallet_outlined,
    Icons.history,
    Icons.notifications_outlined,
    Icons.person_outline,
  ];
  static const tabs = [
    PageId.home,
    PageId.discover,
    PageId.inquiries,
    PageId.rental,
    PageId.session,
  ];
  PageId page = PageId.home;
  bool settings = false;
  Map? summary;
  List<Map>? charges;

  List<Notice> notices = [];
  Set<String> read = {};
  static const storage = FlutterSecureStorage();
  String get key => 'dormora.renter.read.${widget.name}';
  bool loading = false, partial = false, expired = false;
  final scroll = ScrollController();
  int generation = 0;
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Future<Map?> fetch(String path) async {
    try {
      return await widget.api.renterData(path);
    } on DioException catch (e) {
      if (mounted && !expired && e.response?.statusCode == 401) {
        expired = true;
        widget.expired();
      }
      return null;
    } on FormatException {
      return null;
    }
  }

  Future<List<Map>?> rows(String path, String field) async {
    final data = (await fetch(path))?[field];
    return data is List ? data.whereType<Map>().toList() : null;
  }

  Future<void> load() async {
    final id = ++generation;
    setState(() {
      loading = true;
    });
    try {
      final results = await Future.wait([
        fetch('dashboard/summary'),
        rows('rental-inquiries/mine', 'inquiries'),
        rows('rent-records/mine', 'records'),
      ]);
      if (!mounted || expired || id != generation) return;
      final s = (results[0] as Map?)?['summary'];
      final requests = results[1] as List<Map>?,
          records = results[2] as List<Map>?;
      setState(() {
        summary = s is Map && s['role'] == 'renter' ? s : null;

        charges = records;
      });
      final recent = [...?requests]
        ..sort(
          (a, b) =>
              timestamp(b['created_at']).compareTo(timestamp(a['created_at'])),
        );
      final messages = <int, List<Map>>{};
      bool missing = false;
      await Future.wait(
        recent.take(8).map((r) async {
          final number = r['id'];
          if (number is! int || number <= 0) return;
          final list = await rows(
            'rental-inquiries/$number/messages',
            'messages',
          );
          if (list == null) {
            missing = true;
          } else {
            messages[number] = list;
          }
        }),
      );
      if (!mounted || expired || id != generation) return;
      Set<String> saved = read;
      try {
        final raw = await storage.read(key: key);
        if (raw != null) {
          saved = (jsonDecode(raw) as List).whereType<String>().toSet();
        }
      } on Exception {
        missing = true;
      }
      if (!mounted || id != generation) return;
      setState(() {
        partial = missing || requests == null || records == null;
        notices = buildFeed(
          requests ?? [],
          records ?? [],
          messages,
          DateTime.now(),
        );
        read = {...saved, ...read};
      });
    } finally {
      if (mounted && id == generation) setState(() => loading = false);
    }
  }

  Future<void> mark(Iterable<Notice> items) async {
    setState(() => read.addAll(items.map((n) => n.id)));
    final ids = read.toList();
    try {
      await storage.write(
        key: key,
        value: jsonEncode(
          ids.length > 500 ? ids.sublist(ids.length - 500) : ids,
        ),
      );
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Read status could not be saved.')),
        );
      }
    }
  }

  Future<List<Map>?>? tenancies;
  Future<void> refreshPage() async {
    if (page != PageId.rental) return load();
    final request = rows('tenancies/mine', 'tenancies');
    setState(() {
      tenancies = request;
    });
    await request;
  }

  final discovery = GlobalKey<DiscoveryState>();
  final inbox = GlobalKey<InboxState>();
  int? initialInquiry;
  void open(PageId target, {int? inquiryId}) {
    if (inbox.currentState?.sending == true) return;
    if (discovery.currentState?.sending == true) return;
    FocusScope.of(context).unfocus();
    if (target == PageId.session || settings && target == page) {
      setState(() => settings = target == PageId.session);
      return;
    }
    settings = false;
    initialInquiry = inquiryId;
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() => page = target);
    if (target == PageId.rental) refreshPage();

    if (target == PageId.notices && !loading) load();
  }

  ColorScheme get colors => Theme.of(context).colorScheme;
  TextTheme get text => Theme.of(context).textTheme;
  Widget panel(Widget child) => Container(
    decoration: BoxDecoration(
      color: colors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: colors.outlineVariant.withValues(alpha: .55)),
    ),
    padding: const EdgeInsets.all(16),
    child: Material(type: MaterialType.transparency, child: child),
  );
  Widget heading(String title) => Padding(
    padding: const EdgeInsets.only(top: 9, bottom: 2),
    child: Text(
      title,
      style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
    ),
  );
  Widget action(PageId target) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icons[target.index], color: colors.primary),
    title: Text(titles[target.index]),
    trailing: const Icon(Icons.chevron_right),
    onTap: () => open(target),
  );
  Widget line(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
  Widget metric(
    String label,
    String value,
    IconData icon,
    Color tone, {
    bool highlight = false,
  }) => RenterTile(
    icon: icon,
    tone: tone,
    label: label,
    value: value,
    highlight: highlight,
  );
  Widget rental(Map s) {
    if (s['tenancy_id'] == null) {
      return panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('No active room assignment.'),
            action(PageId.discover),
          ],
        ),
      );
    }
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s['current_property_name'] ?? 'Current rental',
            style: text.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          Text(s['current_room_label'] ?? 'Room unavailable'),
          const Divider(height: 24),
          line('Monthly rent', peso(s['monthly_rent'])),
          line(
            'Due each month',
            s['rent_due_day'] == null ? '—' : "Day ${s['rent_due_day']}",
          ),
          line('Move-in date', date(s['move_in_date'])),
          line('Outstanding', peso(s['outstanding_balance'])),
          action(PageId.rent),
          action(PageId.history),
        ],
      ),
    );
  }

  Widget rentalRecords(List<Map> records) {
    final current = records.where((r) => r['status'] == 'active').firstOrNull;
    final past = records.where((r) => r['status'] == 'ended');
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    final today = DateTime.utc(now.year, now.month, now.day);
    final start = DateTime.tryParse("${current?['move_in_date']}");
    final days = start == null
        ? null
        : today
              .difference(DateTime.utc(start.year, start.month, start.day))
              .inDays;
    final upcoming = days != null && days < 0;
    String property(Map row) =>
        row['property_name'] ?? "Property #${row['property_id']}";
    final dark = colors.brightness == Brightness.dark;
    final art = Image.asset(
      'assets/images/renter-home.png',
      width: MediaQuery.sizeOf(context).width < 360 ? 76 : 102,
      height: 106,
      excludeFromSemantics: true,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (current == null) ...[
          RenterIntro(
            title: 'No active rental',
            subtitle: 'Your room details will appear here once a property owner assigns you a room.',
            art: art,
          ),
          const SizedBox(height: 14),
          panel(
            Column(
              children: [action(PageId.inquiries), action(PageId.discover)],
            ),
          ),
        ] else ...[
          RenterIntro(
            status: upcoming ? 'Upcoming move-in' : 'Active rental',
            title: property(current),
            subtitle: current['property_address'] ?? 'Address not recorded',
            art: art,
          ),
          const SizedBox(height: 14),
          OverviewGrid(
            items: [
              metric(
                'Assigned room',
                current['room_label'] ?? 'Not recorded',
                Icons.door_front_door_outlined,
                dark ? Colors.lightBlueAccent : Colors.blue.shade800,
              ),
              metric(
                'Agreed monthly rent',
                peso(current['monthly_rent']),
                Icons.wallet_outlined,
                colors.primary,
                highlight: true,
              ),
              metric(
                'Due each month',
                current['rent_due_day'] == null
                    ? 'Not recorded'
                    : "Day ${current['rent_due_day']}",
                Icons.calendar_today_outlined,
                dark ? Colors.amber : Colors.orange.shade900,
              ),
              metric(
                upcoming ? 'Until move-in' : 'Rental duration',
                days == null
                    ? 'Not recorded'
                    : "${days.abs()} ${days.abs() == 1 ? 'day' : 'days'}",
                Icons.schedule,
                dark
                    ? Colors.deepPurpleAccent.shade100
                    : Colors.deepPurple.shade700,
              ),
            ],
          ),
          const SizedBox(height: 14),
          panel(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Rental information',
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                line('Move-in date', date(current['move_in_date'])),
                line('Tenancy reference', "#${current['id']}"),
                if (current['inquiry_id'] != null)
                  line('Accepted inquiry', "#${current['inquiry_id']}"),
                const Divider(height: 24),
                Text(
                  'Quick actions',
                  style: text.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                action(PageId.rent),
                action(PageId.history),
                action(PageId.inquiries),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(Icons.history, color: colors.primary, size: 21),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Previous rentals',
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              '${past.length}',
              style: text.labelLarge?.copyWith(color: colors.primary),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (past.isEmpty) panel(const Text('No previous rentals yet.')),
        for (final stay in past)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: panel(
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    property(stay),
                    style: text.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (stay['property_address'] != null)
                    Text(
                      stay['property_address'],
                      style: TextStyle(color: colors.onSurfaceVariant),
                    ),
                  const Divider(height: 22),
                  line(
                    stay['room_label'] ?? 'Room not recorded',
                    "Tenancy #${stay['id']}",
                  ),
                  line('Monthly rent', peso(stay['monthly_rent'])),
                  line('Move-in', date(stay['move_in_date'])),
                  line('Move-out', date(stay['move_out_date'])),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget overview(Map s) {
    final dark = colors.brightness == Brightness.dark;
    final cards = [
      metric(
        'Current dorm',
        s['current_property_name'] ?? 'Not assigned',
        Icons.apartment,
        dark ? Colors.lightBlueAccent : Colors.blue.shade800,
      ),
      metric(
        'Monthly rent',
        peso(s['monthly_rent']),
        Icons.wallet_outlined,
        colors.primary,
      ),
      metric(
        'Next unpaid due',
        s['next_due_date'] != null
            ? date(s['next_due_date'])
            : s['payment_status'] == 'no_records'
            ? 'No charge yet'
            : 'None outstanding',
        Icons.calendar_today_outlined,
        dark ? Colors.amber : Colors.orange.shade900,
      ),
      metric(
        'Payment status',
        status(s['payment_status']),
        Icons.credit_card,
        switch (s['payment_status']) {
          'overdue' => colors.error,
          'pending' ||
          'partially_paid' => dark ? Colors.amber : Colors.orange.shade900,
          'paid' => colors.primary,
          _ => colors.onSurfaceVariant,
        },
        highlight: true,
      ),
    ];
    return OverviewGrid(items: cards);
  }

  Widget quickActions() {
    final dark = colors.brightness == Brightness.dark;
    return OverviewGrid(
      items: [
        for (final (target, tone) in [
          (
            PageId.inquiries,
            dark ? Colors.lightBlueAccent : Colors.blue.shade800,
          ),
          (PageId.rental, colors.primary),
          (PageId.rent, dark ? Colors.amber : Colors.orange.shade900),
          (
            PageId.history,
            dark ? Colors.deepPurple.shade200 : Colors.deepPurple.shade600,
          ),
        ])
          RenterTile(
            label: titles[target.index],
            icon: icons[target.index],
            tone: tone,
            onTap: () => open(target),
          ),
      ],
    );
  }

  List<Widget> content() {
    final s = summary;
    final unavailable = loading
        ? const SizedBox.shrink()
        : panel(
            const Text('Could not load this information. Pull down to retry.'),
          );
    switch (page) {
      case PageId.home:
        return [
          RenterWelcome(
            name: widget.name,
            assigned: s?['tenancy_id'] != null,
            browse: () => open(PageId.discover),
          ),
          heading('Overview'),
          if (s == null) unavailable else overview(s),
          heading('Quick actions'),
          quickActions(),
          if (s != null) ...[heading('My rental'), rental(s)],
        ];
      case PageId.rental:
        return [
          FutureBuilder<List<Map>?>(
            future: tenancies,
            builder: (_, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              final records = snapshot.data;
              if (records == null) {
                return panel(
                  Column(
                    children: [
                      const Text('Could not load rental records.'),
                      TextButton(
                        onPressed: refreshPage,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                );
              }
              return rentalRecords(records);
            },
          ),
        ];
      case PageId.discover:
        return [];
      case PageId.inquiries:
        return [];
      case PageId.rent:
      case PageId.history:
        return [
          if (charges == null)
            unavailable
          else if (charges!.isEmpty)
            const PaymentIntro(
              title: 'No rent charges yet.',
              subtitle: 'Monthly charges will appear here when your property owner records them.',
            ),
          if (page == PageId.rent) action(PageId.history),
        ];
      case PageId.notices:
        return [
          if (notices.isNotEmpty)
            NoticeSummary(
              unread: notices.where((n) => !read.contains(n.id)).length,
              partial: partial,
              onRead: () => mark(notices),
            ),
          if (partial)
            panel(
              Row(
                children: [
                  Icon(Icons.sync_problem, color: colors.error),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Some updates are unavailable. Pull down to retry.',
                    ),
                  ),
                ],
              ),
            ),
          if (notices.isEmpty && !loading && !partial)
            panel(
              Column(
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 44,
                    color: colors.primary,
                  ),
                  heading('No updates yet.'),
                  const Text(
                    'Inquiry replies and rent updates will appear here.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          for (final n in notices)
            NoticeTile(
              key: ValueKey(n.id),
              notice: n,
              unread: !read.contains(n.id),
              onTap: () {
                mark([n]);
                open(n.page, inquiryId: n.inquiryId);
              },
            ),
          Text(
            'Includes rent updates, inquiry decisions and replies from up to eight recent conversations. Read status is saved on this device.',
            style: text.bodySmall?.copyWith(
              height: 1.5,
              color: colors.onSurfaceVariant,
            ),
          ),
        ];
      case PageId.session:
        return [widget.session];
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = notices.where((n) => !read.contains(n.id)).length;
    final index = tabs.indexOf(page);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && settings) {
          open(page);
          return;
        }
        if (!didPop && inbox.currentState?.back() == true) return;
        if (!didPop &&
            page == PageId.discover &&
            discovery.currentState?.back() == true) {
          return;
        }
        if (!didPop && page != PageId.home) open(PageId.home);
      },
      child: Scaffold(
        appBar: WorkspaceHeader(
          title: settings ? 'Settings' : titles[page.index],
          name: widget.name,
          settings: settings ? null : () => open(PageId.session),
          back: settings
              ? () => open(page)
              : index < 0
              ? () => open(PageId.home)
              : null,
          refresh: settings
              ? null
              : page == PageId.inquiries
              ? () => inbox.currentState?.refresh()
              : page == PageId.discover
              ? () => discovery.currentState?.refresh()
              : loading && page != PageId.rental
              ? null
              : refreshPage,
          notifications: settings || page == PageId.notices
              ? null
              : () => open(PageId.notices),
          unread: unread,
        ),
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ExcludeFocus(
                excluding: settings,
                child: Offstage(
                  offstage: settings,
                  child: page == PageId.inquiries
                      ? Inbox(
                          key: inbox,
                          api: widget.api,
                          initial: initialInquiry,
                          expired: widget.expired,
                          changed: load,
                        )
                      : page == PageId.discover
                      ? Discovery(
                          key: discovery,
                          api: widget.api,
                          expired: widget.expired,
                          onSent: load,
                          inbox: () => open(PageId.inquiries),
                        )
                      : RefreshIndicator(
                          onRefresh: refreshPage,
                          child:
                              (page == PageId.rent || page == PageId.history) &&
                                  charges != null &&
                                  charges!.isNotEmpty
                              ? Column(
                                  children: [
                                    if (loading)
                                      const LinearProgressIndicator(),
                                    Expanded(
                                      child: page == PageId.history
                                          ? PaymentHistory(
                                              records: charges!,
                                              fetch: (id) => rows(
                                                'rent-records/charges/$id/payments',
                                                'payments',
                                              ),
                                            )
                                          : RentPayments(
                                              records: charges!,
                                              history: () =>
                                                  open(PageId.history),
                                            ),
                                    ),
                                  ],
                                )
                              : ListView(
                                  controller: scroll,
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    10,
                                    16,
                                    24,
                                  ),
                                  children: [
                                    if (loading)
                                      const LinearProgressIndicator(),
                                    for (final item in content())
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 10,
                                        ),
                                        child: item,
                                      ),
                                  ],
                                ),
                        ),
                ),
              ),
              if (settings) widget.session,
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: settings
              ? tabs.length - 1
              : index < 0
              ? 0
              : index,
          onDestinationSelected: (i) => open(tabs[i]),
          labelBehavior:
              MediaQuery.sizeOf(context).width >= 360 &&
                  MediaQuery.textScalerOf(context).scale(12) <= 13
              ? NavigationDestinationLabelBehavior.alwaysShow
              : NavigationDestinationLabelBehavior.onlyShowSelected,
          destinations: [
            for (int i = 0; i < tabs.length; i++)
              NavigationDestination(
                icon: Icon(icons[tabs[i].index]),
                label: const [
                  'Home',
                  'Explore',
                  'Inbox',
                  'Rental',
                  'Account',
                ][i],
              ),
          ],
        ),
      ),
    );
  }
}
