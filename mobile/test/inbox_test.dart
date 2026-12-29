import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/network/api.dart';
import 'package:mobile/features/renter/inbox.dart';

class _Api extends DormoraApi {
  String status = 'pending';
  bool fail = false;
  bool owner = false;
  @override
  Future<Map> ownerInquiries() async {
    owner = true;
    return {
      'inquiries': [
        {...row, 'renter_username': 'Taylor'},
      ],
    };
  }

  @override
  Future<void> reviewInquiry(int id, String decision) async {
    expect(id, 1);
    expect(status, 'pending');
    status = decision;
    if (fail) throw StateError('Response lost');
  }

  final replies = <Map>[];
  Map get row => {
    'id': 1,
    'property_name': 'Maple',
    'property_address': 'Main Road',
    'status': status,
    'can_reply': status != 'withdrawn',
  };
  @override
  Future<Map> renterData(String path) async => path.endsWith('/mine')
      ? {
          'inquiries': [row],
        }
      : {'inquiry': row, 'messages': replies};
  @override
  Future<Map> reply(int id, String text) async {
    expect(id, 1);
    if (fail) throw StateError('offline');
    replies.add({
      'sender_role': owner ? 'property_owner' : 'renter',
      'message_text': text,
    });
    return replies.last;
  }

  @override
  Future<void> withdraw(int id) async {
    expect(id, 1);
    status = 'withdrawn';
  }
}

void main() {
  Widget screen(
    _Api api, {
    int? initial,
    bool owner = false,
    ThemeData? theme,
  }) => MaterialApp(
    theme: theme,
    home: Scaffold(
      body: Inbox(
        owner: owner,
        api: api,
        initial: initial,
        expired: () {},
        changed: () {},
      ),
    ),
  );
  Future<void> tap(WidgetTester t, Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Narrow renter inbox keeps search and status after reading a reply',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final api = _Api();
      addTearDown(api.close);
      api.replies.add({
        'sender_role': 'property_owner',
        'message_text': 'A room is available.',
      });
      await t.pumpWidget(screen(api));
      await t.pumpAndSettle();
      expect(find.text('Your rental inquiries'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Main');
      await tap(t, find.text('Pending 1'));
      await tap(t, find.text('Maple'));
      expect(find.text('Conversation'), findsOneWidget);
      expect(find.text('A room is available.'), findsOneWidget);
      await tap(t, find.text('All inquiries'));
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        'Main',
      );
      expect(
        t
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Pending 1'))
            .selected,
        isTrue,
      );
    },
  );

  testWidgets(
    'Owner searches by renter, cancels rejection, accepts and replies',
    (t) async {
      final api = _Api();
      await t.pumpWidget(screen(api, owner: true));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'tay');
      await t.pumpAndSettle();
      await tap(t, find.text('Maple'));
      expect(find.text('Withdraw inquiry'), findsNothing);
      await tap(t, find.text('Reject'));
      await tap(t, find.text('Cancel'));
      await tap(t, find.text('Accept'));
      expect(api.status, 'pending');
      await tap(t, find.text('Confirm acceptance'));
      expect(api.status, 'accepted');
      expect(find.text('Reject'), findsNothing);
      await t.enterText(find.byType(TextField), 'Welcome');
      await t.pumpAndSettle();
      await tap(t, find.byTooltip('Send reply'));
      expect(find.text('You'), findsOneWidget);
      expect(api.replies.single['message_text'], 'Welcome');
    },
  );

  testWidgets('Narrow owner filters and cancellation preserve a reply draft', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final api = _Api();
    addTearDown(api.close);
    await t.pumpWidget(screen(api, owner: true, theme: ThemeData.dark()));
    await t.pumpAndSettle();
    await tap(t, find.text('All 1'));
    await tap(t, find.text('Pending 1').last);
    await tap(t, find.text('Taylor'));
    await t.enterText(find.byType(TextField), 'Draft reply');
    await tap(t, find.text('Reject'));
    expect(find.text('Reject inquiry?'), findsOneWidget);
    await tap(t, find.text('Cancel'));
    expect(find.text('Draft reply'), findsOneWidget);
    expect(api.status, 'pending');
    expect(api.replies, isEmpty);
  });
  testWidgets('Lost rejection response requires refreshing before acting', (
    t,
  ) async {
    final api = _Api()..fail = true;
    await t.pumpWidget(screen(api, owner: true, initial: 1));
    await t.pumpAndSettle();
    await tap(t, find.text('Reject'));
    await tap(t, find.text('Confirm rejection'));
    expect(find.text('Accept'), findsNothing);
    await tap(t, find.text('Retry'));
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.byTooltip('Send reply'), findsNothing);
  });

  testWidgets('Filter and confirm a pending withdrawal', (t) async {
    final api = _Api();
    await t.pumpWidget(screen(api));
    await t.pumpAndSettle();
    await tap(t, find.text('Accepted 0'));
    expect(find.text('Maple'), findsNothing);
    await tap(t, find.text('Pending 1'));
    await tap(t, find.text('Maple'));
    await tap(t, find.text('Withdraw inquiry'));
    await tap(t, find.text('Cancel'));
    expect(api.status, 'pending');
    await tap(t, find.text('Withdraw inquiry'));
    await tap(t, find.text('Confirm withdrawal'));
    expect(api.status, 'withdrawn');
    expect(find.byTooltip('Send reply'), findsNothing);
    expect(find.text('This conversation is read-only.'), findsOneWidget);
  });
  testWidgets('Accepted conversation keeps draft after network failure', (
    t,
  ) async {
    final api = _Api()
      ..status = 'accepted'
      ..fail = true;
    await t.pumpWidget(screen(api, initial: 1));
    await t.pumpAndSettle();
    expect(find.text('Withdraw inquiry'), findsNothing);
    await t.enterText(find.byType(TextField), 'Hello');
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Send reply'));
    api.fail = false;
    await tap(t, find.text('Retry'));
    expect(api.replies, isEmpty);
    await tap(t, find.byTooltip('Send reply'));
    expect(api.replies.single['message_text'], 'Hello');
  });
}
