import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class TransactionTableApi extends Api {
  @override
  Future<List<RowData>> rows(String path) async => [
    {
      'id': 1,
      'title': 'Book',
      'buyer_name': 'Alice',
      'seller_name': 'Ben',
      'price': 35,
      'payment': 'Cash on Meetup',
      'meetup': 'Arena',
      'status': 'Completed',
      'created_at': '2026-12-02T10:00:00',
    },
    {
      'id': 2,
      'title': 'Book',
      'buyer_name': 'Alice',
      'seller_name': 'Ben',
      'price': 20,
      'payment': 'TNG eWallet Transfer',
      'meetup': 'Library',
      'status': 'Pending',
      'created_at': '2026-12-01T10:00:00',
    },
    {
      'id': 3,
      'title': 'Desk',
      'buyer_name': 'Carol',
      'seller_name': 'Ben',
      'price': 90,
      'payment': 'Cash on Meetup',
      'meetup': 'Arena',
      'status': 'Completed',
      'created_at': '2026-11-30T10:00:00',
    },
  ];
}

void main() {
  testWidgets(
    'Transaction counts follow search and columns expose correct data',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1500, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Records(api: TransactionTableApi(), admin: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('All (3)'), findsOneWidget);
      expect(find.text('Completed (2)'), findsOneWidget);
      expect(find.text('Pending (1)'), findsOneWidget);
      expect(find.text('Rejected (0)'), findsOneWidget);
      final table = tester.widget<AdminTable>(find.byType(AdminTable));
      expect(
        table.columns,
        containsAll(['PAYMENT METHOD', 'MEETUP LOCATION', 'REQUEST DATE']),
      );
      expect(table.sortKeys.first[6], 'Cash on Meetup');
      expect(table.sortKeys.first[7], 'Arena');
      expect(table.sortKeys.first[9], '2026-12-02T10:00:00');
      expect(find.text('2026-12-02'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'Completed (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Showing results 1 to 2 of 2'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Book');
      await tester.pumpAndSettle();
      expect(find.text('All (2)'), findsOneWidget);
      expect(find.text('Completed (1)'), findsOneWidget);
      expect(find.text('Pending (1)'), findsOneWidget);
      expect(find.text('Showing results 1 to 1 of 1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
