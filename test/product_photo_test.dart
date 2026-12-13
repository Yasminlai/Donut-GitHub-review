import 'dart:convert';

import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const photo =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aWQAAAAASUVORK5CYII=';

void main() {
  testWidgets('Product details contain single and multiple images', (
    tester,
  ) async {
    final item = <String, dynamic>{
      'id': 1,
      'title': 'Calculator',
      'category': 'Electronics',
      'price': 10,
      'image': photo,
    };
    await tester.pumpWidget(
      MaterialApp(
        home: ItemDetails(api: Api(), item: item),
      ),
    );
    expect(
      tester.widget<ItemPhoto>(find.byType(ItemPhoto).first).fit,
      BoxFit.contain,
    );
    final multiple = {
      ...item,
      'image': jsonEncode([photo, photo]),
    };
    await tester.pumpWidget(
      MaterialApp(
        home: ItemDetails(api: Api(), item: multiple),
      ),
    );
    expect(find.byType(PageView), findsOneWidget);
    expect(
      tester.widget<ItemPhoto>(find.byType(ItemPhoto).first).fit,
      BoxFit.contain,
    );
  });
}
