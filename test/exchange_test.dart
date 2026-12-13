import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const photo =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aWQAAAAASUVORK5CYII=';

class ExchangeApi extends Api {
  final contributions = <RowData>[];
  final matches = <RowData>[];
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async => {'contributions': contributions, 'matches': matches};
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    if (path == '/exchange') {
      contributions.add({...data!, 'id': 1, 'has_exchanged': false});
      return {'ok': true};
    }
    expect(data?['contribution'], 1);
    contributions.first['has_exchanged'] = true;
    final matched = <String, dynamic>{
      'id': 2,
      'title': 'Surprise book',
      'contribution': 1,
      'image': photo,
      'description': '',
    };
    matches.add(matched);
    return matched;
  }
}

void main() {
  testWidgets('Contribute photo and name, then reveal a match', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ExchangeApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Exchange(api: api, pickPhoto: () async => photo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Contribute Item'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsNothing);
    expect(find.text('Remark (optional)'), findsOneWidget);
    await tester.ensureVisible(find.text('Confirm'));
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Add a photo and enter an item name.'), findsOneWidget);
    await tester.ensureVisible(find.text('Upload Image'));
    await tester.tap(find.text('Upload Image'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'My notebook');
    await tester.ensureVisible(find.text('Confirm'));
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.contributions.single['description'], '');
    expect(api.contributions.single['image'], photo);
    expect(find.text('My notebook'), findsOneWidget);
    await tester.tap(find.text("Let's swap"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Finding your surprise…'), findsOneWidget);
    expect(find.byType(CartoonDonut), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.text('You found a surprise!'), findsOneWidget);
    expect(find.text('Surprise book'), findsOneWidget);
    expect(find.byIcon(Icons.card_giftcard_rounded), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Your item'), findsOneWidget);
    expect(find.text('You received'), findsOneWidget);
    expect(find.text('Surprise book'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Remove waiting contribution requires confirmation', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = WithdrawApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Exchange(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Waiting'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove from exchange pool'));
    await tester.pumpAndSettle();
    expect(find.text('Remove this item?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(api.removed, false);
    await tester.tap(find.byTooltip('Remove from exchange pool'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.removed, true);
    expect(find.text('No contributions yet.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Both sides can review description and confirm', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = DecisionApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Exchange(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Good condition'));
    expect(find.text('Good condition'), findsOneWidget);
    expect(find.text('Awaiting confirmation'), findsOneWidget);
    expect(find.text('Message'), findsNothing);
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.accepted, isTrue);
    expect(find.text('Waiting for other user'), findsOneWidget);
    expect(find.text('Reject'), findsNothing);
    expect(find.text('Message'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('First participant waits until another student joins', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Exchange(api: WaitingApi())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("Let's swap"));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pumpAndSettle();
    expect(find.text('Waiting for a match'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Waiting'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'An empty pool leaves the item available and shows a useful message',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = EmptyPoolApi();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Exchange(api: api)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No photo'), findsOneWidget);
      await tester.tap(find.text("Let's swap"));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Finding your surprise…'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();
      expect(find.text('No match this time'), findsOneWidget);
      expect(
        find.textContaining('Your contribution stays in the pool'),
        findsOneWidget,
      );
      await tester.tap(find.text('Back to Exchange'));
      await tester.pumpAndSettle();
      expect(find.text("Let's swap"), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

class EmptyPoolApi extends Api {
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async => {
    'contributions': [
      {'id': 1, 'title': 'Photo item', 'image': photo, 'has_exchanged': false},
      {'id': 2, 'title': 'Older item', 'image': null, 'has_exchanged': false},
    ],
    'matches': <RowData>[],
  };
  @override
  Future<RowData> send(
    String path, [
    RowData? data,
  ]) async => throw const ApiException(
    'No other items are available yet. Your contribution stays in the pool.',
  );
}

class WaitingApi extends Api {
  bool waiting = false;
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async => {
    'contributions': [
      {
        'id': 1,
        'title': 'Notebook',
        'image': photo,
        'has_exchanged': false,
        'waiting': waiting,
      },
    ],
    'matches': <RowData>[],
  };
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    waiting = true;
    return {'waiting': true};
  }
}

class WithdrawApi extends Api {
  bool removed = false;
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (method == 'DELETE') {
      expect(path, '/exchange/7');
      removed = true;
      return {'ok': true};
    }
    return {
      'contributions': removed
          ? <RowData>[]
          : <RowData>[
              {
                'id': 7,
                'title': 'Notebook',
                'image': photo,
                'has_exchanged': false,
                'waiting': true,
              },
            ],
      'matches': <RowData>[],
    };
  }
}

class DecisionApi extends Api {
  bool accepted = false;
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async => {
    'contributions': <RowData>[
      {'id': 1, 'title': 'Notebook', 'image': photo, 'has_exchanged': true},
    ],
    'matches': <RowData>[
      {
        'id': 2,
        'owner': 9,
        'contribution': 1,
        'title': 'Pencil case',
        'description': 'Good condition',
        'image': photo,
        'match_id': 4,
        'match_status': 'Pending',
        'my_decision': accepted ? 'Accepted' : 'Pending',
      },
    ],
  };
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    expect(path, '/exchange/matches/4/decision');
    accepted = true;
    return {'status': 'Pending'};
  }
}
