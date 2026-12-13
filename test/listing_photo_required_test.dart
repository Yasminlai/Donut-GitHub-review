import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const image =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aWQAAAAASUVORK5CYII=';

class ListingPhotoApi extends Api {
  int saves = 0;
  RowData? lastPayload;
  @override
  Future<List<RowData>> rows(String path) async => [
    {'name': 'Books'},
  ];
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    if (path == '/listings') {
      saves++;
      lastPayload = data;
    }
    return {};
  }
}

void main() {
  testWidgets('A new listing cannot be submitted without a photo', (
    tester,
  ) async {
    final api = ListingPhotoApi();
    await tester.pumpWidget(MaterialApp(home: ListingEditor(api: api)));
    await tester.pumpAndSettle();
    expect(
      find.text('At least one photo is required (up to 4).'),
      findsOneWidget,
    );
    await tester.scrollUntilVisible(find.text('Publish Item'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Publish Item'));
    await tester.pumpAndSettle();
    expect(api.saves, 0);
    expect(find.text('Add at least one photo of your item.'), findsOneWidget);
  });

  testWidgets('Editing an existing photo-free listing requires a photo', (
    tester,
  ) async {
    final api = ListingPhotoApi();
    await tester.pumpWidget(
      MaterialApp(
        home: ListingEditor(
          api: api,
          item: const {
            'id': 1,
            'title': 'Book',
            'price': 20,
            'category': 'Books',
            'condition_name': 'New',
            'description': 'Book',
            'meetup': 'Campus',
            'image': '',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Save Changes'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(api.saves, 0);
    expect(find.text('Add at least one photo of your item.'), findsOneWidget);
  });

  testWidgets('An existing listing with a photo can still be saved', (
    tester,
  ) async {
    final api = ListingPhotoApi();
    await tester.pumpWidget(
      MaterialApp(
        home: ListingEditor(
          api: api,
          item: const {
            'id': 1,
            'title': 'Book',
            'price': 20,
            'category': 'Books',
            'condition_name': 'New',
            'description': 'Book',
            'meetup': 'Campus',
            'image': image,
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Save Changes'), 300, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(api.saves, 1);
    expect(api.lastPayload?['images'], [image]);
  });
}
