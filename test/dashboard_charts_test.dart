import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class AnalyticsApi extends Api {
  @override
  Future<List<RowData>> rows(String path) async {
    if (path == '/requests?admin=true') {
      return [
        {
          'id': 1,
          'created_at': '2025-01-02 12:00:00',
          'category': 'Books',
          'status': 'Completed',
        },
        {
          'id': 2,
          'created_at': '2025-01-12 12:00:00',
          'category': 'Books',
          'status': 'Rejected',
        },
        {
          'id': 3,
          'created_at': '2025-03-01 12:00:00',
          'category': 'Electronics',
          'status': 'Pending',
        },
        {
          'id': 4,
          'created_at': '2026-02-01 12:00:00',
          'category': 'Books',
          'status': 'Approved',
        },
        {'id': 5, 'created_at': null, 'category': 'Books', 'status': 'Pending'},
      ];
    }
    return [];
  }
}

void main() {
  test('Day, week, month and year use calendar boundaries', () {
    final now = DateTime(2024, 2, 29, 12);
    final day = AnalyticsWindow.forPeriod(AnalyticsPeriod.day, now, 2023);
    expect(day.labels.length, 24);
    expect(day.contains(DateTime(2024, 2, 29, 23, 59)), isTrue);
    expect(day.contains(DateTime(2024, 3, 1)), isFalse);
    final week = AnalyticsWindow.forPeriod(AnalyticsPeriod.week, now, 2023);
    expect(week.start, DateTime(2024, 2, 26));
    expect(week.end, DateTime(2024, 3, 4));
    expect(week.bucket(DateTime(2024, 3, 3)), 6);
    final month = AnalyticsWindow.forPeriod(AnalyticsPeriod.month, now, 2023);
    expect(month.labels.length, 29);
    expect(month.bucket(DateTime(2024, 2, 29)), 28);
    final year = AnalyticsWindow.forPeriod(AnalyticsPeriod.year, now, 2023);
    expect(year.contains(DateTime(2023, 12, 31)), isTrue);
    expect(year.contains(DateTime(2024)), isFalse);
  });

  testWidgets('Each chart has an independent period selector', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Dashboard(
            api: AnalyticsApi(),
            logout: () async {},
            now: DateTime(2025, 1, 12, 14),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('transaction-period')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Day').last);
    await tester.pumpAndSettle();
    final daily = tester.widget<MonthlyTransactionsChart>(
      find.byType(MonthlyTransactionsChart),
    );
    expect(daily.counts.length, 24);
    expect(daily.counts[12], 1);
    expect(daily.counts.reduce((a, b) => a + b), 1);
    expect(
      tester
          .widget<CategoryOrdersChart>(find.byType(CategoryOrdersChart))
          .counts,
      {'Books': 2, 'Electronics': 1},
    );
    await tester.tap(find.byKey(const ValueKey('category-period')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Week').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<CategoryOrdersChart>(find.byType(CategoryOrdersChart))
          .counts,
      {'Books': 1},
    );
    expect(find.text('1 request today'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Dashboard charts count requests by year, month and category', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Dashboard(api: AnalyticsApi(), logout: () async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dashboard-analytics-year')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('2025').last);
    await tester.pumpAndSettle();
    final monthly = tester.widget<MonthlyTransactionsChart>(
      find.byType(MonthlyTransactionsChart),
    );
    expect(monthly.counts, [2, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
    final categories = tester.widget<CategoryOrdersChart>(
      find.byType(CategoryOrdersChart),
    );
    expect(categories.counts, {'Books': 2, 'Electronics': 1});
    expect(
      tester.getSize(find.byType(CategoryOrdersChart)).height,
      tester.getSize(find.byType(MonthlyTransactionsChart)).height,
    );
    expect(find.text('3 requests in 2025'), findsOneWidget);
    expect(find.text('2 · 67%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dashboard charts work with no requests on a narrow screen', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(600, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Dashboard(api: ApiWithoutRequests(), logout: () async {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('No category data for this period.'),
      300,
      scrollable: find
          .descendant(
            of: find.byKey(const ValueKey('dashboard-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('No requests for this period.'), findsOneWidget);
    expect(find.text('No category data for this period.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class ApiWithoutRequests extends Api {
  @override
  Future<List<RowData>> rows(String path) async => [];
}
