import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ReuseApi extends Api {
  int calls = 0;
  bool fail = false;
  bool empty = false;
  @override
  Future<List<RowData>> rows(String path) async => [];
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    expect(path, '/reuse-statistics');
    calls++;
    if (fail) throw const ApiException('Unavailable');
    if (empty)
      return {'completedTransactions': 0, 'exchangedItems': 0, 'totalItems': 0};
    final now = DateTime.now();
    final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    return {
      'completedTransactions': 3,
      'exchangedItems': 4,
      'totalItems': 7,
      'monthly': [
        {'month_key': month, 'purchases': 3, 'exchanged_items': 4},
      ],
      'categories': [
        {'category': 'Books', 'item_count': 2},
        {'category': 'Furniture', 'item_count': 1},
      ],
      'personal': {'bought': 1, 'sold': 2, 'exchanged': 1},
    };
  }
}

void main() {
  testWidgets('Shows platform counts and refreshes them', (tester) async {
    final api = ReuseApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ReuseStatisticsCard(api: api)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('7'), findsAtLeastNWidgets(1));
    expect(find.text('3 · 43%'), findsOneWidget);
    expect(find.text('4 · 57%'), findsOneWidget);
    expect(find.text('My Reuse Activity'), findsOneWidget);
    expect(find.text('Monthly Reuse Trends'), findsOneWidget);
    expect(find.text('Completed Purchases by Category'), findsOneWidget);
    expect(find.text('Books'), findsOneWidget);
    await tester.tap(find.byTooltip('About reuse statistics'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('These figures do not measure waste saved.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(
      find.text('3 completed purchases · 4 exchanged items'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Refresh reuse statistics'));
    await tester.pumpAndSettle();
    expect(api.calls, 2);
  });

  testWidgets('Empty activity does not show invented values', (tester) async {
    final api = ReuseApi()..empty = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: ReuseStatisticsCard(api: api)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No completed activity yet.'), findsOneWidget);
    expect(find.text('0 · 0%'), findsNWidgets(2));
  });

  testWidgets('Records tabs switch between requests and community statistics', (
    tester,
  ) async {
    final api = ReuseApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StudentRecordsPage(api: api, user: const {'id': 14}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No transactions to show.'), findsOneWidget);
    await tester.tap(find.text('Reuse Statistics'));
    await tester.pumpAndSettle();
    expect(find.text('7'), findsAtLeastNWidgets(1));
    await tester.tap(find.text('Purchase Request'));
    await tester.pumpAndSettle();
    expect(find.text('No transactions to show.'), findsOneWidget);
  });

  testWidgets('Shows a retryable error rather than fabricated numbers', (
    tester,
  ) async {
    final api = ReuseApi()..fail = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReuseStatisticsCard(api: api, admin: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not load statistics'), findsOneWidget);
    api.fail = false;
    await tester.tap(find.byTooltip('Refresh reuse statistics'));
    await tester.pumpAndSettle();
    expect(find.text('7'), findsAtLeastNWidgets(1));
  });
}
