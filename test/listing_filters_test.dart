import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ListingFilterApi extends Api {
  @override
  Future<List<RowData>> rows(String path) async {
    if (path == '/categories')
      return [
        {'id': 1, 'name': 'Books'},
        {'id': 2, 'name': 'Electronics'},
      ];
    if (path == '/listings')
      return [
        {
          'id': 1,
          'seller': 2,
          'title': 'Cheap Book',
          'category': 'Books',
          'condition_name': 'Used: Good',
          'price': 10,
        },
        {
          'id': 2,
          'seller': 2,
          'title': 'Pricey Book',
          'category': 'Books',
          'condition_name': 'Used: Good',
          'price': 90,
        },
        {
          'id': 3,
          'seller': 2,
          'title': 'New Book',
          'category': 'Books',
          'condition_name': 'New',
          'price': 20,
        },
        {
          'id': 4,
          'seller': 2,
          'title': 'Old Tablet',
          'category': 'Electronics',
          'condition_name': 'Good',
          'price': 20,
        },
      ];
    if (path == '/saved-listings')
      return [
        {'id': 1},
        {'id': 3},
      ];
    return [];
  }

  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async => {};
}

class HigherPriceApi extends ListingFilterApi {
  @override
  Future<List<RowData>> rows(String path) async {
    final rows = await super.rows(path);
    if (path == '/listings') {
      return [
        ...rows,
        {
          'id': 5,
          'seller': 2,
          'title': 'Premium Desk',
          'category': 'Books',
          'condition_name': 'New',
          'price': 245,
        },
      ];
    }
    return rows;
  }
}

void main() {
  testWidgets(
    'Price range adapts to listings over RM100 without imposing a maximum',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: StudentHome(
            api: HigherPriceApi(),
            user: const {'id': 1, 'name': 'Tester'},
            logout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await tester.dragUntilVisible(
        find.byKey(const ValueKey('filter-price-range')),
        find.byKey(const ValueKey('filter-options')),
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      final slider = tester.widget<RangeSlider>(
        find.byKey(const ValueKey('filter-price-range')),
      );
      expect(slider.max, 250);
      expect(find.text('No maximum'), findsOneWidget);
      slider.onChanged!(const RangeValues(200, 250));
      await tester.pump();
      await tester.tap(find.text('Apply Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Premium Desk'), findsOneWidget);
      expect(find.text('Cheap Book'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Filters combine category, condition and price with search and saved items',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        MaterialApp(
          home: StudentHome(
            api: ListingFilterApi(),
            user: const {'id': 1, 'name': 'Tester'},
            logout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(ListingFilterSheet),
          matching: find.text('Books'),
        ),
      );
      final good = find.descendant(
        of: find.byType(ListingFilterSheet),
        matching: find.text('Used: Good'),
      );
      await tester.dragUntilVisible(
        good,
        find.byKey(const ValueKey('filter-options')),
        const Offset(0, -200),
      );
      await tester.drag(
        find.byKey(const ValueKey('filter-options')),
        const Offset(0, -240),
      );
      await tester.pumpAndSettle();
      await tester.tap(good);
      await tester.dragUntilVisible(
        find.byKey(const ValueKey('filter-price-range')),
        find.byKey(const ValueKey('filter-options')),
        const Offset(0, -200),
      );
      tester
          .widget<RangeSlider>(find.byKey(const ValueKey('filter-price-range')))
          .onChanged!(const RangeValues(0, 20));
      await tester.pump();
      await tester.tap(find.text('Apply Filters'));
      await tester.pumpAndSettle();
      expect(find.text('Cheap Book'), findsOneWidget);
      expect(find.text('Pricey Book'), findsNothing);
      expect(find.text('New Book'), findsNothing);
      expect(find.text('Old Tablet'), findsNothing);
      await tester.enterText(find.byType(TextFormField), 'cheap');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Saved items'));
      await tester.pumpAndSettle();
      expect(find.text('Cheap Book'), findsOneWidget);
      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset'));
      await tester.tap(find.text('Apply Filters'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), '');
      await tester.pumpAndSettle();
      expect(find.text('Cheap Book'), findsOneWidget);
      expect(find.text('New Book'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Price slider shows both values and reset restores full range', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ListingFilterSheet(initial: ListingFilters(), priceLimit: 100),
        ),
      ),
    );
    await tester.dragUntilVisible(
      find.byKey(const ValueKey('filter-price-range')),
      find.byKey(const ValueKey('filter-options')),
      const Offset(0, -200),
    );
    tester
        .widget<RangeSlider>(find.byKey(const ValueKey('filter-price-range')))
        .onChanged!(const RangeValues(20, 80));
    await tester.pumpAndSettle();
    expect(find.text('RM 20.00'), findsOneWidget);
    expect(find.text('RM 80.00'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<RangeSlider>(find.byKey(const ValueKey('filter-price-range')))
          .values,
      const RangeValues(0, 100),
    );
    expect(tester.takeException(), isNull);
  });
}
