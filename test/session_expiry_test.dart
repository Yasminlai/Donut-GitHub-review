import 'package:donut/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('Expired session returns student to sign in from a nested page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var expired = false;
    final api = Api(
      createClient: () => MockClient((request) async {
        if (expired)
          return http.Response('{"error":"Sign in to continue."}', 401);
        if (request.url.path.endsWith('/login'))
          return http.Response(
            '{"token":"session","user":{"id":1,"name":"Student","email":"student@student.tarc.edu.my","role":"STUDENT"}}',
            200,
          );
        if (request.url.path.endsWith('/profile/picture'))
          return http.Response('{"image":""}', 200);
        return http.Response('[]', 200);
      }),
    );
    await tester.pumpWidget(DonutApp(api: api));
    await tester.enterText(find.byType(TextField).first, 'student');
    await tester.enterText(find.byType(TextField).last, 'password123');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change Username'));
    await tester.pumpAndSettle();
    expect(find.text('Change Username'), findsOneWidget);
    expired = true;
    await expectLater(api.rows('/notifications'), throwsA(isA<ApiException>()));
    await tester.pumpAndSettle();
    expect(find.text('Hi there!'), findsOneWidget);
    expect(
      find.text('Your session has ended. Please sign in again.'),
      findsOneWidget,
    );
  });
  test('Authenticated 401 clears session and calls expiry handler', () async {
    final api = Api(
      createClient: () => MockClient(
        (request) async =>
            http.Response('{"error":"Sign in to continue."}', 401),
      ),
    );
    api.token = 'expired';
    var expired = 0;
    api.onSessionExpired = () => expired++;
    await expectLater(api.call('/notifications'), throwsA(isA<ApiException>()));
    expect(api.token, isNull);
    expect(expired, 1);
  });
  test('Wrong credentials do not trigger expiry when signed out', () async {
    final api = Api(
      createClient: () => MockClient(
        (request) async =>
            http.Response('{"error":"Incorrect password."}', 401),
      ),
    );
    var expired = 0;
    api.onSessionExpired = () => expired++;
    await expectLater(
      api.send('/login', {'email': 'user', 'password': 'wrong'}),
      throwsA(isA<ApiException>()),
    );
    expect(expired, 0);
  });
}
