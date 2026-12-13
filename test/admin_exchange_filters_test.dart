import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ExchangeFilterApi extends Api {
  String? stoppedReason;
  @override
  Future<List<RowData>> rows(String path) async => [
    {
      'id': 1,
      'title': 'Old contribution',
      'owner_name': 'Sam',
      'owner_email': 'sam@example.test',
      'image': null,
    },
    {
      'id': 2,
      'title': 'Waiting item',
      'owner_name': 'Lee',
      'owner_email': 'lee@example.test',
      'image': 'data:image/png;base64,AA==',
      'waiting': true,
    },
  ];
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    stoppedReason = data?['reason'] as String?;
    return {'ok': true};
  }
}

class FinishedAdminApi extends Api {
  @override
  Future<List<RowData>> rows(String path) async => [
    {
      'id': 9,
      'title': 'Finished gift',
      'owner_name': 'Lee',
      'owner_email': 'lee@example.test',
      'recipient': 2,
      'recipient_name': 'Sam',
      'has_exchanged': true,
      'finished': true,
    },
  ];
}

void main() {
  testWidgets('Finished exchanges are visible and cannot be stopped', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1600, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AdminExchanges(api: FinishedAdminApi())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Finished (1)'), findsOneWidget);
    expect(find.byTooltip('Stop exchange'), findsNothing);
    await tester.tap(find.text('Finished (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Finished gift'), findsOneWidget);
  });
  testWidgets('Exchange filters omit no-photo while preserving old records', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AdminExchanges(api: ExchangeFilterApi())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'No photo'), findsNothing);
    for (final name in [
      'All (2)',
      'Available (0)',
      'Waiting (1)',
      'Awaiting confirmation (0)',
      'Matched (0)',
      'Finished (0)',
      'Cancelled (0)',
      'Removed (0)',
    ]) {
      expect(find.widgetWithText(ChoiceChip, name), findsOneWidget);
    }
    expect(find.text('Old contribution'), findsOneWidget);
    expect(find.text('No photo'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Waiting (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Waiting item'), findsOneWidget);
    expect(find.text('Old contribution'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Stopping exchange requires a reason and sends it', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1600, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = ExchangeFilterApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AdminExchanges(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Stop exchange'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a reason.'), findsOneWidget);
    expect(api.stoppedReason, isNull);
    await tester.tap(find.text('Safety concern'));
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.stoppedReason, 'Safety concern');
  });
}
