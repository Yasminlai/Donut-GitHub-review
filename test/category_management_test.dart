import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class CategoryApi extends Api {
  final List<RowData> data = [
    {'id': 1, 'name': 'Books', 'suggest_percent': 75, 'listing_count': 1},
  ];
  @override
  Future<List<RowData>> rows(String path) async {
    if (path == '/admin/categories' || path == '/categories')
      return data.map((row) => Map<String, dynamic>.from(row)).toList();
    if (path == '/listings')
      return [
        {
          'id': 3,
          'seller': 2,
          'title': 'Board Game',
          'category': 'Games',
          'condition_name': 'New',
          'price': 20,
        },
      ];
    return [];
  }

  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (path == '/admin/categories' && method == 'POST') {
      this.data.add({
        'id': 2,
        'name': data!['name'],
        'suggest_percent': data['suggestPercent'],
        'listing_count': 0,
      });
    } else if (path == '/admin/categories/2' && method == 'PUT') {
      this.data.last['name'] = data!['name'];
      this.data.last['suggest_percent'] = data['suggestPercent'];
    } else if (path == '/admin/categories/2' && method == 'DELETE') {
      this.data.removeLast();
    }
    return {'ok': true};
  }
}

void main() {
  testWidgets('Admin can create, edit and delete a category and its rate', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = CategoryApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AdminCategories(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('75%'), findsOneWidget);
    await tester.tap(find.byTooltip('Create Category'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Category name'),
      'Games',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Suggestion rate (%)'),
      '101',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a whole percentage from 0 to 100.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Suggestion rate (%)'),
      '85',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Games'), findsOneWidget);
    expect(find.text('85%'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit category').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Category name'),
      'Tabletop',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Suggestion rate (%)'),
      '90',
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Tabletop'), findsOneWidget);
    expect(find.text('90%'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete category').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Tabletop'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Student category choices come from the server', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = CategoryApi();
    api.data.add({
      'id': 2,
      'name': 'Games',
      'suggest_percent': 85,
      'listing_count': 0,
    });
    await tester.pumpWidget(
      MaterialApp(
        home: StudentHome(
          api: api,
          user: const {'id': 1, 'name': 'User'},
          logout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filters'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(ListingFilterSheet),
        matching: find.text('Games'),
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(ListingFilterSheet),
        matching: find.text('Games'),
      ),
    );
    await tester.tap(find.text('Apply Filters'));
    await tester.pumpAndSettle();
    expect(find.text('Board Game'), findsOneWidget);
    await tester.tap(find.byTooltip('New Listing'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    expect(find.text('Games'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
