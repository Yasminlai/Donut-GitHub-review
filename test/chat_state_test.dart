import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ChatApi extends Api {
  final messages = <RowData>[];
  int loads = 0;
  @override
  Future<List<RowData>> rows(String path) async {
    loads++;
    return path == '/chats' ? <RowData>[] : List<RowData>.from(messages);
  }

  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (path.endsWith('/state'))
      return {'status': 'Accepted', 'incoming': false};
    return super.call(path, method: method, data: data);
  }

  @override
  Future<RowData> send(String path, [RowData? data]) async {
    messages.add({
      'id': 1,
      'mine': true,
      'text': data?['text'],
      'image': data?['image'],
    });
    return {'ok': true};
  }
}

void main() {
  testWidgets(
    'Sending and timed refresh do not return a Future from setState',
    (tester) async {
      final api = ChatApi();
      await tester.pumpWidget(
        MaterialApp(
          home: DonutChatPage(api: api, chat: {'id': 2, 'title': 'Exchange'}),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.tap(find.byTooltip('Send message'));
      await tester.pumpAndSettle();
      expect(find.text('Hello'), findsOneWidget);
      expect(tester.takeException(), isNull);
      final previousLoads = api.loads;
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(api.loads, greaterThan(previousLoads));
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Chat header shows the other user', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DonutChatPage(
          api: ChatApi(),
          chat: {
            'id': 2,
            'title': 'Blind Donut Exchange',
            'other_name': 'Yasmin',
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Yasmin'), findsOneWidget);
    expect(find.text('Blind Donut Exchange'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Inbox can refresh without a setState error', (tester) async {
    await tester.pumpWidget(MaterialApp(home: DonutInbox(api: ChatApi())));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
