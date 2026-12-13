import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class BadgeApi extends Api {
  int unread = 2;
  int friendRequests = 0;
  @override
  Future<List<RowData>> rows(String path) async {
    if (path == '/chats')
      return [
        {
          'id': 7,
          'title': 'Exchange',
          'other_name': 'Yasmin',
          'unread': unread,
        },
      ];
    if (path == '/chats/7/messages') {
      unread = 0;
      return [
        {'text': 'Hello', 'mine': false},
      ];
    }
    if (path == '/friend-requests')
      return List.generate(friendRequests, (index) => {'id': index + 1});
    return [];
  }

  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async => {'status': 'Accepted'};
}

void main() {
  testWidgets('Message badge refreshes and clears after reading', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = BadgeApi();
    await tester.pumpWidget(
      MaterialApp(
        home: StudentHome(
          api: api,
          user: {'id': 1, 'name': 'User'},
          logout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final badgeFinder = find.descendant(
      of: find.byTooltip('Messages'),
      matching: find.byType(Badge),
    );
    expect(tester.widget<Badge>(badgeFinder).isLabelVisible, isTrue);
    expect(
      find.descendant(of: badgeFinder, matching: find.text('2')),
      findsOneWidget,
    );
    api.unread = 4;
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: badgeFinder, matching: find.text('4')),
      findsOneWidget,
    );
    api.friendRequests = 1;
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: badgeFinder, matching: find.text('5')),
      findsOneWidget,
    );
    api.friendRequests = 0;
    await tester.tap(find.byTooltip('Messages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yasmin'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(tester.widget<Badge>(badgeFinder).isLabelVisible, isFalse);
    expect(tester.takeException(), isNull);
  });
}
