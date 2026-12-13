import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class RequestApi extends Api {
  RequestApi(this.request);
  final RowData request;
  String? openedChat;

  @override
  Future<List<RowData>> rows(String path) async {
    if (path.startsWith('/requests?')) return [request];
    if (path.endsWith('/messages')) return [];
    return [];
  }

  @override
  Future<RowData> send(String path, [RowData? data]) async {
    if (path.startsWith('/chats/request/')) {
      openedChat = path;
      return {'id': 5, 'other_name': 'James Kim'};
    }
    return {};
  }

  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (path.endsWith('/state')) return {'status': 'Accepted'};
    return {};
  }
}

RowData request(String status) => {
  'id': 38,
  'listing_id': 46,
  'title': 'Bumbbell 5kg*2',
  'buyer': 14,
  'buyer_name': 'Yasmin',
  'seller': 38,
  'seller_name': 'James Kim',
  'price': 35,
  'meetup': 'Arena',
  'payment': 'Cash on Meetup',
  'status': status,
  'created_at': '2026-12-02 10:00',
  'meetup_at': '2026-12-03T01:30:00Z',
  if (status == 'Completed') 'completed_at': '2026-12-03 02:00',
  if (status == 'Rejected') 'rejected_at': '2026-12-03 03:00',
};

void main() {
  testWidgets('Buyer sees request details and can contact seller', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = RequestApi(request('Completed'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Records(api: api, user: const {'id': 14}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Total: RM 35.00'), findsOneWidget);
    expect(find.text('Meetup location: Arena'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('request-status-38')));
    await tester.pumpAndSettle();
    expect(find.text('Request tracking'), findsOneWidget);
    expect(find.text('Request placed'), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    await tester.drag(
      find.byKey(const ValueKey('purchase-request-details-list')),
      const Offset(0, -500),
    );
    await tester.pumpAndSettle();
    expect(find.text('Paid by: Cash on Meetup'), findsOneWidget);
    expect(find.text('James Kim'), findsOneWidget);
    await tester.tap(find.text('Contact Seller'));
    await tester.pumpAndSettle();
    expect(api.openedChat, '/chats/request/38');
    expect(find.text('James Kim'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Rejected tracking does not show approval and seller keeps actions',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = RequestApi(request('Rejected'));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Records(api: api, user: const {'id': 38}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('request-status-38')));
      await tester.pumpAndSettle();
      expect(find.text('Rejected'), findsOneWidget);
      expect(find.text('2026-12-03 03:00'), findsOneWidget);
      expect(find.text('Approved'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Contact Buyer'),
        200,
        scrollable: find.descendant(
          of: find.byKey(const ValueKey('purchase-request-details-list')),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text('Payment method: Cash on Meetup'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Seller can still mark approved requests completed', (
    tester,
  ) async {
    final api = RequestApi(request('Approved'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Records(api: api, user: const {'id': 38}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mark Completed'), findsOneWidget);
    final button = find.widgetWithText(FilledButton, 'Mark Completed');
    expect(
      find.descendant(of: button, matching: find.byIcon(Icons.check_rounded)),
      findsOneWidget,
    );
    expect(
      tester.widget<FilledButton>(button).style!.backgroundColor!.resolve({}),
      const Color(0xff49b882),
    );
    final status = find.byKey(const ValueKey('request-status-38'));
    expect(
      tester.getRect(button).right,
      closeTo(tester.getRect(status).right, 1),
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text('Mark as completed?'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
