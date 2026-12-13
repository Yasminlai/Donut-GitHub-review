import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const photo =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aWQAAAAASUVORK5CYII=';

class RequestApi extends Api {
  RequestApi(this.status, this.incoming);
  String status;
  bool incoming;
  final messages = <RowData>[];
  String? action;
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async => {'status': status, 'incoming': incoming};
  @override
  Future<List<RowData>> rows(String path) async => messages;
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    if (path.endsWith('/request')) {
      action = data?['action'];
      status = action == 'Reject' ? 'Rejected' : 'Accepted';
    } else {
      messages.add({
        'mine': true,
        'text': data?['text'],
        'image': data?['image'],
      });
      if (status == 'New') {
        status = 'Pending';
        incoming = false;
      }
    }
    return {'ok': true};
  }
}

void main() {
  testWidgets('First photo sends and waits for recipient', (tester) async {
    final api = RequestApi('New', false);
    await tester.pumpWidget(
      MaterialApp(
        home: DonutChatPage(
          api: api,
          chat: {'id': 2, 'other_name': 'Yasmin'},
          pickPhoto: () async => photo,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Send photo'));
    await tester.pumpAndSettle();
    expect(api.messages.single['image'], photo);
    expect(
      find.text('Waiting for the other user to accept your message request.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Send photo'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Recipient can read first message and send friend request', (
    tester,
  ) async {
    final api = RequestApi('Pending', true);
    api.messages.add({'mine': false, 'text': 'Hello', 'image': null});
    await tester.pumpWidget(
      MaterialApp(
        home: DonutChatPage(api: api, chat: {'id': 2, 'other_name': 'Yasmin'}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    await tester.tap(find.text('Add to friend'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.action, 'Add friend');
    expect(find.byTooltip('Send message'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
