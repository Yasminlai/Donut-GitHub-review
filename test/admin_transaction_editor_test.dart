import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ModerationPolicyApi extends Api {
  RowData? stopInput;
  final RowData transaction = {
    'id': 38,
    'title': 'Desk',
    'buyer_name': 'Alice',
    'seller_name': 'Ben',
    'price': 35,
    'payment': 'Cash on Meetup',
    'meetup': 'Arena',
    'status': 'Pending',
    'created_at': '2026-12-01T09:00:00',
  };
  @override
  Future<List<RowData>> rows(String path) async {
    if (path == '/requests?admin=true')
      return [Map<String, dynamic>.from(transaction)];
    if (path == '/listings?view=admin')
      return [
        {
          'id': 7,
          'title': 'Desk',
          'seller': 2,
          'seller_name': 'Ben',
          'category': 'Furniture',
          'price': 35,
          'status': 'Available',
        },
      ];
    return [];
  }

  @override
  Future<RowData> send(String path, [RowData? data]) async {
    if (path == '/admin/requests/38/cancel') {
      stopInput = data;
      transaction['status'] = 'Cancelled';
      transaction['stop_reason'] = data!['reason'];
      transaction['stopped_by_name'] = 'Alex';
      transaction['stopped_at'] = '2026-12-09T10:00:00';
    }
    return {'ok': true};
  }
}

void main() {
  testWidgets(
    'Stopping approved transaction requires explicit choice to relist',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1500, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = ModerationPolicyApi();
      api.transaction['status'] = 'Approved';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Records(api: api, admin: true)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('admin-horizontal-scrollview')),
        const Offset(-900, 0),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Stop transaction'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isFalse,
      );
      await tester.tap(find.text('Make the item available again'));
      await tester.enterText(find.byType(TextField).last, 'Resolved');
      await tester.tap(find.text('Stop Transaction'));
      await tester.pumpAndSettle();
      expect(api.stopInput?['relist'], isTrue);
    },
  );

  testWidgets('Admin can only stop a transaction with a reason', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = ModerationPolicyApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Records(api: api, admin: true)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Create Transaction'), findsNothing);
    expect(find.byTooltip('Edit transaction'), findsNothing);
    expect(find.byTooltip('Delete transaction'), findsNothing);
    await tester.drag(
      find.byKey(const ValueKey('admin-horizontal-scrollview')),
      const Offset(-900, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Stop transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop Transaction'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a reason for stopping this transaction.'),
      findsOneWidget,
    );
    expect(api.stopInput, isNull);
    await tester.enterText(
      find.byType(TextField).last,
      'Listing violates marketplace rules',
    );
    await tester.tap(find.text('Stop Transaction'));
    await tester.pumpAndSettle();
    expect(api.stopInput?['reason'], 'Listing violates marketplace rules');
    expect(find.byTooltip('Stop transaction'), findsNothing);
    await tester.drag(
      find.byKey(const ValueKey('admin-horizontal-scrollview')),
      const Offset(-900, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('View transaction'));
    await tester.pumpAndSettle();
    expect(
      find.text('Reason: Listing violates marketplace rules'),
      findsOneWidget,
    );
    expect(find.text('Stopped by: Alex'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin listing management has no create or edit action', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Moderation(
            api: ModerationPolicyApi(),
            users: false,
            forceDesktop: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Create Listing'), findsNothing);
    expect(find.byTooltip('Edit listing'), findsNothing);
    expect(find.byTooltip('View listing'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stopped transaction details explain the admin action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PurchaseRequestDetails(
          api: ModerationPolicyApi(),
          isSeller: false,
          row: const {
            'id': 38,
            'title': 'Desk',
            'price': 35,
            'status': 'Cancelled',
            'stop_reason': 'Listing violates marketplace rules',
            'stopped_by_name': 'Alex',
            'stopped_at': '2026-12-09T10:00:00',
            'seller_name': 'Ben',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Stopped by: Administrator Alex'), findsOneWidget);
    expect(
      find.text('Reason: Listing violates marketplace rules'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
