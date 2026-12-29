import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'owner_access.dart';
import '../renter/payment_widgets.dart';

import '../../core/network/api.dart';
import '../renter/feed.dart' show date, peso, status;

const methods = {
  'cash': 'Cash',
  'bank_transfer': 'Bank transfer',
  'e_wallet': 'E-wallet',
  'other': 'Other',
};
String _today() => DateTime.now()
    .toUtc()
    .add(const Duration(hours: 8))
    .toIso8601String()
    .substring(0, 10);
int? _cents(dynamic value) {
  final parts = RegExp(r'^(\d{1,13})(?:\.(\d{1,2}))?$').firstMatch('$value');
  if (parts == null) return null;
  return int.parse(parts[1]!) * 100 +
      int.parse((parts[2] ?? '').padRight(2, '0'));
}

String _name(Map r) =>
    "${r['property_name']} · ${r['room_label']} · ${r['renter_username']}";

class OwnerRentRecords extends StatefulWidget {
  const OwnerRentRecords({
    super.key,
    required this.api,
    required this.expired,
    required this.changed,
    required this.back,
  });
  final DormoraApi api;
  final VoidCallback expired, changed, back;
  @override
  State<OwnerRentRecords> createState() => OwnerRentRecordsState();
}

class OwnerRentRecordsState extends State<OwnerRentRecords> {
  bool get keepOnTabChange => creating || (selected != null && !history);
  List<Map> records = [], active = [], payments = [];
  Map? selected;
  bool creating = false, history = false, busy = false, failed = false;
  String notice = '', filter = 'all';
  final search = TextEditingController();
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

  void reset() {
    creating = false;
    selected = null;
    history = false;
    payments = [];
  }

  void back() {
    if (busy) return;
    if (creating || selected != null) {
      setState(reset);
    } else {
      widget.back();
    }
  }

  Future<void> load({String message = ''}) async {
    if (busy) return;
    setState(() {
      busy = true;
      failed = false;
      notice = message;
    });
    try {
      final data = await Future.wait([
        widget.api.ownerRentRecords(),
        widget.api.ownerTenancies(),
      ], eagerError: true);
      if (!mounted) return;
      records = data.first;
      active = data.last.where((r) => r['status'] == 'active').toList();
    } catch (e) {
      if (!mounted) return;
      if (e is DioException && e.response?.statusCode == 401) {
        widget.expired();
        return;
      }
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> showHistory(Map r) async {
    setState(() {
      busy = true;
      notice = '';
    });
    try {
      payments = await widget.api.chargePayments(r['charge_id']);
      if (!mounted) return;
      selected = r;
      history = true;
    } catch (e) {
      if (!mounted) return;
      if (e is DioException && e.response?.statusCode == 401) {
        widget.expired();
        return;
      }
      notice =
          'Could not load payment history for charge #${r['charge_id']}. Try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save(Map<String, dynamic> data) async {
    if (busy) return;
    setState(() => busy = true);
    var message = creating ? 'Monthly charge created.' : 'Payment recorded.';
    try {
      if (creating) {
        await widget.api.createCharge(
          data['tenancy_id'],
          data['billing_month'],
        );
      } else {
        await widget.api.recordPayment(data);
      }
    } catch (e) {
      if (!mounted) return;
      final code = e is DioException ? e.response?.statusCode : null;
      if (code == 401) {
        widget.expired();
        return;
      }
      if (code != null && code >= 400 && code < 500 && code != 408) {
        final body = (e as DioException).response?.data;
        message = body is Map && body['detail'] is String
            ? body['detail']
            : 'Request declined. Check the details and try again.';
      } else {
        message = creating
            ? 'Charge unconfirmed. Check the ledger before retrying.'
            : 'Payment unconfirmed. Check payment history for charge #${selected!['charge_id']} before retrying.';
      }
    }
    if (!mounted) return;
    reset();
    search.clear();
    filter = 'all';
    busy = false;
    widget.changed();
    await load(message: message);
  }

  Widget summary() {
    String total(String field) {
      var sum = 0;
      for (final r in records) {
        final n = _cents(r[field]);
        if (n == null) return '—';
        sum += n;
      }
      return peso(sum / 100);
    }

    final overdue = records
        .where((r) => r['payment_status'] == 'overdue')
        .length;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        PaymentIntro(
          title: 'Rent overview',
          subtitle: 'Outstanding balance',
          amount: total('balance_due'),
          overdue: overdue > 0,
        ),
        PaymentCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Column(
              children: [
                PaymentLine('Total charges', '${records.length}'),
                PaymentLine(
                  'Total paid',
                  total('total_paid'),
                  color: colors.primary,
                ),
                PaymentLine(
                  'Overdue charges',
                  '$overdue',
                  color: overdue > 0 ? colors.error : null,
                ),
              ],
            ),
          ),
        ),
        if (active.isEmpty)
          const Text('Assign a tenant to create monthly charges.')
        else
          FilledButton.icon(
            onPressed: () => setState(() {
              creating = true;
              notice = '';
            }),
            icon: const Icon(Icons.add),
            label: const Text('Create monthly charge'),
          ),
      ],
    );
  }

  Widget charge(Map r) {
    final theme = Theme.of(context);
    final state = r['payment_status'];
    final due = _cents(r['amount_due']), paid = _cents(r['total_paid']);
    final tone = paymentTone(context, state);
    return PaymentCard(
      margin: const EdgeInsets.only(top: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  date(r['billing_month'], month: true),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                PaymentBadge(state),
              ],
            ),
            const SizedBox(height: 8),
            Text(_name(r), style: theme.textTheme.titleSmall),
            Text(
              "Charge #${r['charge_id']} \u00b7 Due ${date(r['due_date'])}",
              style: theme.textTheme.bodySmall,
            ),
            const Divider(height: 22),
            PaymentLine('Monthly rent', peso(r['amount_due'])),
            PaymentLine('Recorded paid', peso(r['total_paid'])),
            PaymentLine(
              'Remaining balance',
              peso(r['balance_due']),
              color: tone,
            ),
            if (due != null && due > 0 && paid != null) ...[
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: (paid / due).clamp(0.0, 1.0),
                color: tone,
                minHeight: 8,
                borderRadius: BorderRadius.circular(6),
                semanticsLabel: 'Payment progress',
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                if ((_cents(r['balance_due']) ?? 0) > 0)
                  FilledButton(
                    onPressed: () => setState(() {
                      selected = r;
                      notice = '';
                    }),
                    child: const Text('Record payment'),
                  ),
                TextButton.icon(
                  onPressed: () => showHistory(r),
                  icon: const Icon(Icons.history, size: 18),
                  label: const Text('Payment history'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget ledger() {
    final query = search.text.trim().toLowerCase();
    final rows = records
        .where(
          (r) =>
              (filter == 'all' || filter == r['payment_status']) &&
              "${_name(r)} ${r['billing_month']} ${date(r['billing_month'], month: true)} #${r['charge_id']}"
                  .toLowerCase()
                  .contains(query),
        )
        .toList();
    return RefreshIndicator(
      onRefresh: () => load(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (notice.isNotEmpty)
            Semantics(liveRegion: true, child: Text(notice)),
          if (failed) ...[
            const Text('Unable to load rent records.'),
            TextButton(
              onPressed: () => load(message: notice),
              child: const Text('Retry'),
            ),
          ] else ...[
            summary(),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Monthly rent ledger',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: _field(context, 'Search charges', Icons.search)
                  .copyWith(
                    hintText: 'Tenant, room, property or month',
                    suffixIcon: search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(search.clear),
                            icon: const Icon(Icons.close),
                          ),
                  ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final s in [
                  'all',
                  'pending',
                  'partially_paid',
                  'paid',
                  'overdue',
                ])
                  ChoiceChip(
                    shape: const StadiumBorder(),
                    showCheckmark: false,
                    selectedColor: Theme.of(context).colorScheme.primary,
                    labelStyle: TextStyle(
                      color: filter == s
                          ? Theme.of(context).colorScheme.onPrimary
                          : Theme.of(context).colorScheme.onSurface,
                    ),
                    label: Text(s == 'all' ? 'All' : status(s)),
                    selected: filter == s,
                    onSelected: (_) => setState(() => filter = s),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Showing ${rows.length} of ${records.length} recent charges',
              style: Theme.of(context).textTheme.labelMedium,
            ),
            if (rows.isEmpty)
              Text(
                records.isEmpty
                    ? 'No rent charges yet.'
                    : 'No matching charges.',
              ),
            ...rows.map(charge),
          ],
        ],
      ),
    );
  }

  Widget historyView() {
    final r = selected!;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        PaymentIntro(
          title: date(r['billing_month'], month: true),
          subtitle: "${_name(r)} \u00b7 Charge #${r['charge_id']}",
        ),
        PaymentCard(
          margin: const EdgeInsets.symmetric(vertical: 14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                PaymentLine(
                  'Recorded paid',
                  peso(r['total_paid']),
                  color: theme.colorScheme.primary,
                ),
                PaymentLine(
                  'Remaining balance',
                  peso(r['balance_due']),
                  color: paymentTone(context, r['payment_status']),
                ),
              ],
            ),
          ),
        ),
        Text(
          'Recorded payments (${payments.length})',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        if (payments.isEmpty) const Text('No payments recorded.'),
        for (final p in payments)
          PaymentCard(
            margin: const EdgeInsets.only(top: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PaymentLine(
                    "Payment #${p['id']}",
                    peso(p['amount']),
                    color: theme.colorScheme.primary,
                  ),
                  const Divider(),
                  PaymentLine('Date received', date(p['paid_on'])),
                  PaymentLine(
                    'Method',
                    methods[p['payment_method']] ??
                        p['payment_method'] ??
                        'Not specified',
                  ),
                  const SizedBox(height: 8),
                  Text('Reference or note', style: theme.textTheme.labelMedium),
                  SelectableText(p['reference_note'] ?? 'No note'),
                ],
              ),
            ),
          ),
      ],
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
            child: Text(
              history
                  ? 'Payment history'
                  : creating
                  ? 'Monthly charge'
                  : selected != null
                  ? 'Record payment'
                  : 'Rent Records',
            ),
          ),
          actions: [
            if (!busy && !creating && selected == null)
              IconButton(
                onPressed: () => load(),
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh),
              ),
            const OwnerSettingsButton(),
          ],
        ),
        body: SafeArea(
          child: busy
              ? const Center(child: CircularProgressIndicator())
              : history
              ? historyView()
              : creating || selected != null
              ? _RentForm(
                  active: active,
                  records: records,
                  charge: selected,
                  save: save,
                )
              : ledger(),
        ),
      ),
    );
  }
}

class _RentForm extends StatefulWidget {
  const _RentForm({
    required this.active,
    required this.records,
    required this.charge,
    required this.save,
  });
  final List<Map> active, records;
  final Map? charge;
  final ValueChanged<Map<String, dynamic>> save;
  @override
  State<_RentForm> createState() => _RentFormState();
}

class _RentFormState extends State<_RentForm> {
  final form = GlobalKey<FormState>();
  late Map tenant = widget.active.first;
  String month = _today().substring(0, 7),
      amount = '',
      method = 'cash',
      paidOn = _today(),
      note = '';
  bool review = false;
  @override
  Widget build(BuildContext context) {
    final r = widget.charge;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              if (r == null) ...[
                const PaymentIntro(
                  title: 'Create a charge',
                  subtitle: 'Select an active tenancy and billing month.',
                ),
                DropdownButtonFormField<Map>(
                  isExpanded: true,
                  initialValue: tenant,
                  decoration: _field(
                    context,
                    'Active tenancy',
                    Icons.people_outline,
                  ),
                  items: [
                    for (final t in widget.active)
                      DropdownMenuItem(
                        value: t,
                        child: Text(_name(t), overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => tenant = v!),
                ),
                PaymentCard(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _name(tenant),
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const Divider(),
                        PaymentLine(
                          'Monthly rent',
                          peso(tenant['monthly_rent']),
                        ),
                        PaymentLine('Move-in', date(tenant['move_in_date'])),
                        PaymentLine(
                          'Rent due',
                          "Day ${tenant['rent_due_day']}",
                        ),
                      ],
                    ),
                  ),
                ),
                TextFormField(
                  initialValue: month,
                  decoration: _field(
                    context,
                    'Billing month (YYYY-MM)',
                    Icons.calendar_month,
                  ),
                  validator: (v) {
                    month = v!.trim();
                    if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(month)) {
                      return 'Use YYYY-MM.';
                    }
                    if (month.compareTo(
                          tenant['move_in_date'].toString().substring(0, 7),
                        ) <
                        0) {
                      return 'Choose the move-in month or later.';
                    }
                    if (widget.records.any(
                      (row) =>
                          row['tenancy_id'] == tenant['id'] &&
                          row['billing_month'].toString().startsWith(month),
                    )) {
                      return 'This month already has a charge.';
                    }
                    return null;
                  },
                ),
                Text(
                  "The full rent of ${peso(tenant['monthly_rent'])} applies, including the move-in month. No money will be collected.",
                ),
                FilledButton(
                  onPressed: () {
                    if (form.currentState!.validate()) {
                      widget.save({
                        'tenancy_id': tenant['id'],
                        'billing_month': month,
                      });
                    }
                  },
                  child: const Text('Create charge'),
                ),
              ] else ...[
                PaymentIntro(
                  title: review ? 'Review payment' : 'Record a payment',
                  subtitle:
                      "${_name(r)}\n${date(r['billing_month'], month: true)} \u00b7 Charge #${r['charge_id']}",
                  footer: PaymentLine('Balance', peso(r['balance_due'])),
                ),
                if (!review) ...[
                  TextFormField(
                    initialValue: amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: _field(
                      context,
                      'Amount received (₱)',
                      Icons.payments_outlined,
                    ),
                    validator: (v) {
                      amount = v!.trim();
                      final n = _cents(amount);
                      if (n == null || n <= 0) {
                        return 'Enter a positive amount with up to two decimals.';
                      }
                      if (n > (_cents(r['balance_due']) ?? 0)) {
                        return 'Amount exceeds the balance.';
                      }
                      return null;
                    },
                  ),
                  DropdownButtonFormField(
                    isExpanded: true,
                    initialValue: method,
                    decoration: _field(
                      context,
                      'Payment method',
                      Icons.wallet_outlined,
                    ),
                    items: [
                      for (final e in methods.entries)
                        DropdownMenuItem(value: e.key, child: Text(e.value)),
                    ],
                    onChanged: (v) => method = v!,
                  ),
                  TextFormField(
                    initialValue: paidOn,
                    decoration: _field(
                      context,
                      'Received in Manila',
                      Icons.event,
                    ).copyWith(helperText: 'YYYY-MM-DD'),
                    validator: (v) {
                      paidOn = v!.trim();
                      final d = DateTime.tryParse(paidOn);
                      if (d == null ||
                          d.toIso8601String().split('T').first != paidOn ||
                          paidOn.compareTo(_today()) > 0) {
                        return 'Enter a valid date through today.';
                      }
                      return null;
                    },
                  ),
                  TextFormField(
                    initialValue: note,
                    maxLength: 200,
                    decoration: _field(
                      context,
                      'Reference or note (optional)',
                      Icons.notes,
                    ),
                    onChanged: (v) => note = v.trim(),
                  ),
                  FilledButton(
                    onPressed: () {
                      if (form.currentState!.validate()) {
                        FocusScope.of(context).unfocus();
                        setState(() => review = true);
                      }
                    },
                    child: const Text('Review payment'),
                  ),
                ] else ...[
                  PaymentCard(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          PaymentLine(
                            'Received',
                            peso(amount),
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          PaymentLine('Payment method', methods[method]!),
                          PaymentLine('Received on', date(paidOn)),
                          if (note.isNotEmpty)
                            PaymentLine('Reference or note', note),
                          const Divider(),
                          PaymentLine(
                            'Balance after payment',
                            peso(
                              (_cents(r['balance_due'])! - _cents(amount)!) /
                                  100,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Text(
                    'Confirm you received this payment outside Dormora. This entry cannot be edited or deleted here.',
                  ),
                  FilledButton(
                    onPressed: () => widget.save({
                      'charge_id': r['charge_id'],
                      'amount': amount,
                      'payment_method': method,
                      'paid_on': paidOn,
                      'reference_note': note.isEmpty ? null : note,
                    }),
                    child: const Text('Confirm payment'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => review = false),
                    child: const Text('Edit details'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

InputDecoration _field(BuildContext context, String label, IconData icon) {
  final colors = Theme.of(context).colorScheme;
  return InputDecoration(
    labelText: label,
    prefixIcon: Icon(icon, size: 20),
    prefixIconColor: colors.primary,
    filled: true,
    fillColor: colors.surfaceContainerLowest,
    errorMaxLines: 4,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: BorderSide(color: colors.outlineVariant),
    ),
  );
}
