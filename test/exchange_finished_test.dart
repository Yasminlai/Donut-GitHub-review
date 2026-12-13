import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FinishExchangeApi extends Api {
  bool myFinished = false;
  bool allFinished = false;
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async => {
    'contributions': [
      {'id': 1, 'title': 'My gift', 'has_exchanged': true},
    ],
    'matches': [
      {
        'id': 2,
        'contribution': 1,
        'owner': 2,
        'title': 'Other gift',
        'match_id': 7,
        'match_status': allFinished ? 'Finished' : 'Confirmed',
        'my_finished': myFinished,
      },
    ],
  };
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    expect(path, '/exchange/matches/7/finish');
    myFinished = true;
    return {'status': 'Confirmed'};
  }
}

void main() {
  testWidgets('A participant marks finished and waits for the other', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FinishExchangeApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Exchange(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Mark as finished'));
    await tester.tap(find.text('Mark as finished'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.myFinished, isTrue);
    expect(find.text('Waiting for other user to finish'), findsOneWidget);
    expect(find.text('Mark as finished'), findsNothing);
    api.allFinished = true;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.text('Finished'), findsOneWidget);
    expect(find.text('Mark as finished'), findsNothing);
  });
}
