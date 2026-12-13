import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ReservedApi extends Api {
  bool deleted = false;
  @override
  Future<List<RowData>> rows(String path) async => [
    {'id': 1, 'title': 'Desk', 'price': 10, 'status': 'Reserved'},
  ];
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (method == 'DELETE') deleted = true;
    return {};
  }
}

void main() {
  testWidgets('Reserved listing explains why removal is blocked', (
    tester,
  ) async {
    final api = ReservedApi();
    await tester.pumpWidget(MaterialApp(home: MyListings(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.textContaining('approved transaction'), findsOneWidget);
    expect(api.deleted, isFalse);
  });
}
