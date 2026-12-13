import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ButtonApi extends Api {
  @override
  Future<RowData> send(String path, [RowData? data]) async => {
    'id': 2,
    'match_id': 4,
    'title': 'Gift',
    'description': '',
    'image': '',
  };
}

void main() {
  testWidgets('Accept and reject buttons are equally sized on one row', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(home: ExchangeReveal(api: ButtonApi(), contributionId: 1)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    final accept = find.widgetWithText(OutlinedButton, 'Accept');
    final reject = find.widgetWithText(OutlinedButton, 'Reject');
    final later = find.widgetWithText(OutlinedButton, 'Decide later');
    expect(tester.getSize(accept), tester.getSize(reject));
    expect(later, findsNothing);
    expect(tester.getTopLeft(accept).dy, tester.getTopLeft(reject).dy);
    expect(tester.takeException(), isNull);
  });
}
