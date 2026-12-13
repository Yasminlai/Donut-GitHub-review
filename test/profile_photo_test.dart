import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const photo =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/aWQAAAAASUVORK5CYII=';

class ProfileApi extends Api {
  String saved = '';
  String? savedName;
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    if (path == '/profile/email/request') return {'email': data!['email']};
    if (path == '/profile/email/verify')
      return {'email': 'new@student.tarc.edu.my'};
    return {};
  }

  @override
  Future<List<RowData>> rows(String path) async => [];
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (path == '/profile/picture') {
      if (method == 'PUT') saved = data?['image'] as String;
      if (method == 'DELETE') saved = '';
      return {'image': saved};
    }
    if (path == '/profile/name' && method == 'PUT') {
      savedName = data?['name'] as String;
      return {'name': savedName};
    }
    return {};
  }
}

void main() {
  testWidgets('Student verifies a new campus email', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeCampusEmailPage(
          api: ProfileApi(),
          currentEmail: 'old@student.tarc.edu.my',
        ),
      ),
    );
    await tester.enterText(
      find.byType(TextField).at(0),
      'new@student.tarc.edu.my',
    );
    await tester.enterText(find.byType(TextField).at(1), 'password123');
    await tester.tap(find.text('Send Verification Code'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter the verification code sent to new@student.tarc.edu.my.'),
      findsOneWidget,
    );
    expect(find.text('Verify and Change Email'), findsOneWidget);
  });
  testWidgets('Student can change their username', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ProfileApi();
    await tester.pumpWidget(
      MaterialApp(
        home: StudentHome(
          api: api,
          user: const {
            'id': 1,
            'name': 'Yasmin',
            'email': 'yasmin@student.tarc.edu.my',
          },
          logout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Change Username'), findsNothing);
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Change Campus Email'), findsOneWidget);
    expect(find.text('Change Password'), findsOneWidget);
    await tester.tap(find.text('Change Username'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '  New Name  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.savedName, 'New Name');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('New Name'), findsOneWidget);
  });
  testWidgets('Profile picture can be saved, loaded and removed', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = ProfileApi();
    Widget app() => MaterialApp(
      home: StudentHome(
        api: api,
        user: {
          'id': 1,
          'name': 'Yasmin',
          'email': 'yasmin@student.tarc.edu.my',
        },
        logout: () async {},
        pickProfilePhoto: () async => photo,
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Y'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('profile-photo')));
    await tester.pumpAndSettle();
    expect(api.saved, photo);
    expect(find.text('Remove photo'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Remove photo'), findsNothing);
    await tester.longPress(find.byKey(const ValueKey('profile-photo')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.saved, '');
    expect(find.text('Y'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
