import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FriendProfileApi extends Api {
  String friendStatus = 'None';
  bool incoming = false;
  String messageStatus = 'Accepted';
  String? sentPath;
  @override
  Future<List<RowData>> rows(String path) async => [];
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (path.endsWith('/profile'))
      return {
        'id': 8,
        'name': 'Yasmin',
        'verified': true,
        'friend_status': friendStatus,
        'friend_incoming': incoming,
        'message_status': messageStatus,
      };
    return {'status': messageStatus, 'incoming': false};
  }

  @override
  Future<RowData> send(String path, [RowData? data]) async {
    sentPath = path;
    if (path.endsWith('/friend-request')) {
      friendStatus = 'Pending';
      incoming = false;
    }
    if (path.endsWith('/decision')) {
      friendStatus = data?['decision'] == 'Accept' ? 'Accepted' : 'Rejected';
    }
    return {'ok': true};
  }
}

void main() {
  testWidgets('Accepted message can open profile and send friend request', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FriendProfileApi();
    await tester.pumpWidget(
      MaterialApp(
        home: DonutChatPage(
          api: api,
          chat: const {'id': 7, 'other_name': 'Yasmin'},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yasmin'));
    await tester.pumpAndSettle();
    expect(find.text('✓ Verified Student'), findsOneWidget);
    await tester.tap(find.text('Add Friend'));
    await tester.pumpAndSettle();
    expect(api.sentPath, '/chats/7/friend-request');
    expect(find.text('Friend request sent'), findsOneWidget);
    expect(find.text('Add Friend'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Incoming friend request can be accepted from the profile', (
    tester,
  ) async {
    final api = FriendProfileApi()
      ..friendStatus = 'Pending'
      ..incoming = true;
    await tester.pumpWidget(
      MaterialApp(home: ChatUserProfilePage(api: api, chatId: 7)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Accept'));
    await tester.pumpAndSettle();
    expect(api.sentPath, '/friend-requests/8/decision');
    expect(find.text('Friends'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Message request must be accepted before adding a friend from profile',
    (tester) async {
      final api = FriendProfileApi()..messageStatus = 'Pending';
      await tester.pumpWidget(
        MaterialApp(home: ChatUserProfilePage(api: api, chatId: 7)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Add Friend'), findsNothing);
      expect(
        find.text('Accept the message request before adding a friend.'),
        findsOneWidget,
      );
    },
  );
}
