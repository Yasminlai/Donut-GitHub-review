import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class RecordsFilterApi extends Api {
  @override
  Future<List<RowData>> rows(String path) async => [
    {
      'id': 1,
      'title': 'Desk',
      'buyer': 14,
      'seller': 38,
      'status': 'Completed',
      'price': 30,
    },
    {
      'id': 2,
      'title': 'Book',
      'buyer': 38,
      'seller': 14,
      'status': 'Completed',
      'price': 10,
    },
  ];
}

void main() {
  testWidgets('All, Buying and Selling show the appropriate records', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Records(
            api: RecordsFilterApi(),
            user: const {'id': 14},
            showHeader: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Desk'), findsOneWidget);
    expect(find.text('Book'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('records-filter-Buying')));
    await tester.pumpAndSettle();
    expect(find.text('Desk'), findsOneWidget);
    expect(find.text('Book'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('records-filter-Selling')));
    await tester.pumpAndSettle();
    expect(find.text('Desk'), findsNothing);
    expect(find.text('Book'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('records-filter-All')));
    await tester.pumpAndSettle();
    expect(find.text('Desk'), findsOneWidget);
    expect(find.text('Book'), findsOneWidget);
  });
}
