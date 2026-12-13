import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class CampusApi extends Api {
  final List<(String, RowData?)> calls = [];
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    calls.add((path, data));
    if (path == '/register') return {'registrationId': 'registration-token'};
    if (path == '/login') {
      return {
        'token': 'test',
        'user': {'role': 'STUDENT'},
      };
    }
    return {};
  }
}

class ExistingAccountApi extends CampusApi {
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    if (path == '/login') {
      calls.add((path, data));
      return {'verificationRequired': true, 'registrationId': 'existing-token'};
    }
    return super.send(path, data);
  }
}

void main() {
  testWidgets('Unverified existing account is guided to verify on sign in', (tester) async {
    final api = ExistingAccountApi();
    await tester.pumpWidget(MaterialApp(home: AuthScreen(api: api, onLogin: (_) {})));
    await tester.enterText(find.byType(TextField).first, 'student');
    await tester.enterText(find.byType(TextField).last, 'password123');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Verify your email'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.pump();
    await tester.tap(find.text('Verify Email'));
    await tester.pumpAndSettle();
    expect(api.calls.last.$1, '/verify');
    expect(api.calls.last.$2?['registrationId'], 'existing-token');
  });
  testWidgets('Sign in appends campus domain and handles a pasted full email', (
    tester,
  ) async {
    final api = CampusApi();
    await tester.pumpWidget(
      MaterialApp(
        home: AuthScreen(api: api, onLogin: (_) {}),
      ),
    );
    expect(find.text('@student.tarc.edu.my'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).first,
      'demo-student23@student.tarc.edu.my',
    );
    expect(find.text('demo-student23'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'password123');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(api.calls.single.$1, '/login');
    expect(api.calls.single.$2?['email'], 'demo-student23@student.tarc.edu.my');
  });

  testWidgets(
    'Sign up, verification and resend use the complete campus email',
    (tester) async {
      final api = CampusApi();
      await tester.pumpWidget(
        MaterialApp(
          home: AuthScreen(api: api, onLogin: (_) {}),
        ),
      );
      await tester.tap(find.text("Don't have an account? Sign up"));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Student');
      await tester.enterText(find.byType(TextField).at(1), 'student123');
      await tester.enterText(find.byType(TextField).at(2), 'password123');
      await tester.ensureVisible(find.text('Sign Up'));
      await tester.tap(find.text('Sign Up'));
      await tester.pumpAndSettle();
      expect(api.calls.single.$2?['email'], 'student123@student.tarc.edu.my');
      expect(
        find.textContaining('student123@student.tarc.edu.my'),
        findsOneWidget,
      );
      await tester.tap(find.text('Resend code'));
      await tester.pumpAndSettle();
      expect(api.calls.last.$1, '/resend');
      expect(api.calls.last.$2?['email'], 'student123@student.tarc.edu.my');
      expect(api.calls.last.$2?['registrationId'], 'registration-token');
      expect(api.calls.last.$2?.containsKey('password'), isFalse);
      await tester.enterText(find.byType(TextField).last, '123456');
      await tester.pump();
      await tester.tap(find.text('Verify Email'));
      await tester.pumpAndSettle();
      expect(api.calls.last.$1, '/verify');
      expect(api.calls.last.$2?['registrationId'], 'registration-token');
      expect(api.calls.last.$2?['email'], 'student123@student.tarc.edu.my');
    },
  );

  testWidgets('A different domain is not submitted', (tester) async {
    final api = CampusApi();
    await tester.pumpWidget(
      MaterialApp(
        home: AuthScreen(api: api, onLogin: (_) {}),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'student@example.com');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter the part of your campus email before @.'),
      findsOneWidget,
    );
    expect(api.calls, isEmpty);
  });
}
