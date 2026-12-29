import 'package:intl/intl.dart';

enum PageId {
  home,
  discover,
  inquiries,
  rental,
  rent,
  history,
  notices,
  session,
}

typedef Notice = ({
  String id,
  String title,
  String detail,
  DateTime time,
  PageId page,
  int? inquiryId,
});
final _currency = NumberFormat.currency(
  locale: 'en_PH',
  symbol: '₱',
  decimalDigits: 2,
);
String peso(dynamic value) {
  final number = num.tryParse('$value');
  return number == null || !number.isFinite ? '—' : _currency.format(number);
}

String date(dynamic value, {bool month = false}) {
  final parsed = DateTime.tryParse(
    '$value'.length == 7 ? '$value-01' : '$value',
  );
  return parsed == null
      ? '—'
      : DateFormat(month ? 'MMMM yyyy' : 'MMM d, yyyy').format(parsed);
}

String status(dynamic value) =>
    const {
      'paid': 'Paid',
      'pending': 'Pending',
      'partially_paid': 'Partially paid',
      'overdue': 'Overdue',
      'no_records': 'No charges yet',
      'accepted': 'Accepted',
      'rejected': 'Rejected',
      'withdrawn': 'Withdrawn',
    }[value] ??
    'Unavailable';
DateTime timestamp(dynamic input) =>
    DateTime.tryParse('$input') ?? DateTime.utc(1970);

List<Notice> buildFeed(
  List<Map> inquiries,
  List<Map> charges,
  Map<int, List<Map>> threads,
  DateTime now, {
  bool owner = false,
}) {
  final feed = <Notice>[];
  final local = now.toUtc().add(const Duration(hours: 8));
  final today = DateTime.utc(local.year, local.month, local.day);
  for (final row in inquiries) {
    final id = row['id'], state = row['status'];
    final property = row['property_name'] ?? 'Rental';
    if (owner && state == 'pending') {
      feed.add((
        id: 'inquiry:$id:pending',
        title: 'New rental inquiry',
        detail: "$property \u00b7 ${row['renter_username'] ?? 'Renter'}",
        time: timestamp(row['created_at']),
        page: PageId.inquiries,
        inquiryId: id,
      ));
    }
    if (!owner && (state == 'accepted' || state == 'rejected')) {
      feed.add((
        id: 'inquiry:$id:$state',
        title: 'Inquiry $state',
        detail: '$property',
        time: timestamp(row['reviewed_at'] ?? row['created_at']),
        page: PageId.inquiries,
        inquiryId: id,
      ));
    }
    final incoming =
        (threads[id] ?? <Map>[])
            .where(
              (m) =>
                  m['kind'] == 'reply' &&
                  m['sender_role'] == (owner ? 'renter' : 'property_owner'),
            )
            .toList()
          ..sort(
            (a, b) =>
                timestamp(b['created_at'])
                    .compareTo(timestamp(a['created_at'])),
          );
    if (incoming.isNotEmpty) {
      final m = incoming.first;
      feed.add((
        id: 'reply:$id:${m['id']}',
        title: owner ? 'Renter replied' : 'Property owner replied',
        detail: '$property',
        time: timestamp(m['created_at']),
        page: PageId.inquiries,
        inquiryId: id,
      ));
    }
  }
  for (final r in charges) {
    final id = r['charge_id'],
        balance = num.tryParse('${r['balance_due']}'),
        paid = num.tryParse('${r['total_paid']}');
    final due = DateTime.tryParse('${r['due_date']}');
    if (balance == null) continue;
    final place = owner
        ? "${r['property_name']} \u00b7 ${r['room_label'] ?? 'Rental'}"
        : r['property_name'];
    if (balance > 0 &&
        due != null &&
        DateTime.utc(due.year, due.month, due.day).difference(today).inDays <=
            7) {
      final late =
          DateTime.utc(due.year, due.month, due.day).isBefore(today) ||
          r['payment_status'] == 'overdue';
      feed.add((
        id: 'due:$id:$late',
        title: late ? 'Rent overdue' : 'Rent due soon',
        detail: "$place · ${peso(balance)} due ${date(r['due_date'])}",
        time: now,
        page: PageId.rent,
        inquiryId: null,
      ));
    }
    if (!owner && paid != null && paid > 0) {
      feed.add((
        id: 'paid:$id:$paid',
        title: balance <= 0
            ? 'Rent recorded as fully paid'
            : 'Rent payment recorded',
        detail:
            "${date(r['billing_month'], month: true)} · ${peso(paid)} paid · ${peso(balance)} remaining",
        time: timestamp(r['created_at']),
        page: PageId.history,
        inquiryId: null,
      ));
    }
  }
  feed.sort((a, b) => b.time.compareTo(a.time));
  return feed.take(40).toList();
}
