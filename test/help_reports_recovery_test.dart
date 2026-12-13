import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class HelpTestApi extends Api {
  RowData? reportDecision;
  final calls = <String>[];
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    calls.add(path);
    if (path == '/support/request-code')
      return {'verificationId': 'support-token'};
    if (path == '/support/tickets') {
      expect(data?['code'], '123456');
      return {'id': 17};
    }
    if (path == '/password-reset/request') return {'resetId': 'reset-token'};
    if (path == '/password-reset/confirm') {
      expect(data?['code'], '123456');
      expect(data?['newPassword'], 'newpassword');
      return {'ok': true};
    }
    if (path == '/admin/reports/9') {
      reportDecision = data;
      return {'ok': true};
    }
    return {};
  }

  @override
  Future<List<RowData>> rows(String path) async {
    if (path == '/admin/support')
      return [
        {
          'id': 11,
          'email': 'user@student.tarc.edu.my',
          'subject': 'Help',
          'message': 'Account issue',
          'status': 'Open',
          'created_at': '2026-12-09',
        },
      ];
    if (path == '/admin/listings/7/reports')
      return [
        {
          'id': 9,
          'status': reportDecision == null
              ? 'Pending'
              : reportDecision!['status'],
          'reason': 'Misleading information',
          'reporter_name': 'Student',
          'created_at': '2026-12-09',
        },
      ];
    return [];
  }

  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (path == '/notifications/3/exchange')
      return {
        'id': 5,
        'title': 'Gift',
        'action': 'Cancelled',
        'reason': 'Safety concern',
        'administrator_name': 'Admin',
      };
    return {};
  }
}

void main() {
  testWidgets('Admin reads and replies to a support request', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = HelpTestApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: AdminSupport(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('View support request'));
    await tester.pumpAndSettle();
    expect(find.text('Account issue'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'We will help.');
    await tester.tap(find.text('Send Reply'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('/admin/support/11/reply'));
  });
  testWidgets('Report requires a reason and supports suggestions', (
    tester,
  ) async {
    String? submitted;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => submitted = await showDialog<String>(
                context: context,
                builder: (_) => const ListingReportDialog(),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a reason.'), findsOneWidget);
    await tester.ensureVisible(find.text('Suspected scam'));
    await tester.tap(find.text('Suspected scam'));
    await tester.tap(find.text('Submit Report'));
    await tester.pumpAndSettle();
    expect(submitted, 'Suspected scam');
  });

  testWidgets('Support request verifies email before submission', (
    tester,
  ) async {
    final api = HelpTestApi();
    await tester.pumpWidget(MaterialApp(home: ContactAdminPage(api: api)));
    await tester.enterText(find.byType(TextField).at(0), 'student');
    await tester.enterText(find.byType(TextField).at(1), 'Account issue');
    await tester.enterText(find.byType(TextField).at(2), 'Please help');
    await tester.ensureVisible(find.text('Send Verification Code'));
    await tester.tap(find.text('Send Verification Code'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Submit Request'));
    await tester.enterText(find.byType(TextField).last, '123456');
    await tester.tap(find.text('Submit Request'));
    await tester.pumpAndSettle();
    expect(find.text('Request #17 submitted'), findsOneWidget);
  });

  testWidgets('Password reset checks confirmation then submits code', (
    tester,
  ) async {
    final api = HelpTestApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ForgotPasswordPage(api: api),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'student');
    await tester.tap(find.text('Send Code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '123456');
    await tester.enterText(find.byType(TextField).at(2), 'newpassword');
    await tester.enterText(find.byType(TextField).at(3), 'different');
    final resetButton = find.widgetWithText(FilledButton, 'Reset Password');
    await tester.ensureVisible(resetButton);
    await tester.tap(resetButton);
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(3), 'newpassword');
    await tester.ensureVisible(resetButton);
    await tester.tap(resetButton);
    await tester.pumpAndSettle();
    expect(api.calls, contains('/password-reset/confirm'));
  });

  testWidgets('Admin can review a report with a note', (tester) async {
    final api = HelpTestApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<bool>(
                context: context,
                builder: (_) => ListingReportsDialog(
                  api: api,
                  listing: const {'id': 7, 'title': 'Desk'},
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Misleading information'), findsOneWidget);
    await tester.tap(find.text('Dismiss report'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Reviewed');
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.reportDecision?['status'], 'Dismissed');
    expect(api.reportDecision?['note'], 'Reviewed');
  });

  testWidgets('Exchange notification opens specific item details', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ExchangeModerationNotificationPage(
          api: HelpTestApi(),
          notification: const {'id': 3},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Gift'), findsOneWidget);
    expect(find.text('Safety concern'), findsOneWidget);
    expect(find.text('Open Exchange'), findsOneWidget);
  });
}
