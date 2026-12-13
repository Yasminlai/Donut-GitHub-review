import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ConditionRateApi extends Api {
  final List<RowData> conditions = [
    {'name': 'New', 'suggest_percent': 100},
    {'name': 'Used: Like New', 'suggest_percent': 90},
    {'name': 'Used: Good', 'suggest_percent': 80},
    {'name': 'Used: Fair', 'suggest_percent': 60},
  ];
  RowData? saved;
  bool fail = false;
  @override
  Future<List<RowData>> rows(String path) async =>
      conditions.map((row) => Map<String, dynamic>.from(row)).toList();
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (fail) throw const ApiException('Could not save the rate.');
    saved = data;
    conditions.firstWhere(
      (row) => row['name'] == data!['condition'],
    )['suggest_percent'] = data!['suggestPercent'];
    return {'ok': true};
  }
}

void main() {
  testWidgets('Admin edits a condition rate and invalid values are rejected', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 850));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = ConditionRateApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AdminConditionRates(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Used: Good'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit condition rate').at(2));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '101');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter a whole percentage from 0 to 100.'),
      findsOneWidget,
    );
    expect(api.saved, isNull);
    await tester.enterText(find.byType(TextField), '65');
    api.fail = true;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save the rate.'), findsOneWidget);
    expect(find.text('65'), findsOneWidget);
    api.fail = false;
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.saved, {'condition': 'Used: Good', 'suggestPercent': 65});
    expect(find.text('65%'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
