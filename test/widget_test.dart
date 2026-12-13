import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Create user keeps inputs on validation and server errors', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = FailingCreateUserApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Moderation(api: api, users: true)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create User'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), 'Yasmin');
    await tester.enterText(fields.at(2), 'yasmin@student.tarc.edu.my');
    await tester.enterText(fields.at(3), '1234');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Use at least 8 characters for your password.'),
      findsOneWidget,
    );
    expect(find.text('Yasmin'), findsOneWidget);
    expect(api.calls, 0);
    await tester.enterText(find.byType(TextField).at(3), 'validpassword');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('This email is already registered.'), findsOneWidget);
    expect(find.text('Yasmin'), findsOneWidget);
    expect(find.text('Create user'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin can edit a user without a dialog error', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = EditUserTestApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Moderation(api: api, users: true)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit student'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), 'Updated Name');
    expect(tester.widget<TextField>(fields.at(2)).readOnly, isTrue);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.saved?['name'], 'Updated Name');
    expect(api.saved?.containsKey('email'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Admin can suspend and restore a user', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = ModerationTestApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Moderation(api: api, users: true)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Create User'), findsOneWidget);
    await tester.tap(find.text('Suspend'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suspend Account'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a reason.'), findsOneWidget);
    expect(api.suspended, isFalse);
    await tester.enterText(find.byType(TextField).last, 'Policy violation');
    await tester.tap(find.text('Suspend Account'));
    await tester.pumpAndSettle();
    expect(api.reason, 'Policy violation');
    expect(find.text('Restore'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Suspend'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Profile opens liked products', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: StudentHome(
          api: LikedMarketplaceApi(),
          user: {'id': 1, 'name': 'Student', 'email': 'student@example.test'},
          logout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Save item').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liked Products'));
    await tester.pumpAndSettle();
    expect(find.text('Liked book'), findsOneWidget);
    expect(find.text('Other book'), findsNothing);
  });

  testWidgets(
    'Save from product details persists and syncs with liked products',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = LikedMarketplaceApi();
      Widget app() => MaterialApp(
        home: StudentHome(
          api: api,
          user: {'id': 99, 'name': 'Student', 'email': 'student@example.test'},
          logout: () async {},
        ),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Liked book'));
      await tester.pumpAndSettle();
      expect(find.text('Meetup Location'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('A useful book')).style?.color,
        Colors.black,
      );
      expect(
        tester.getTopLeft(find.byTooltip('Save item')).dy,
        greaterThan(tester.getTopLeft(find.byTooltip('Report listing')).dy),
      );
      await tester.tap(find.byTooltip('Save item'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Unsave item'), findsOneWidget);
      expect(api.savedIds, contains(1));
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Unsave item'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Liked Products'));
      await tester.pumpAndSettle();
      expect(find.text('Liked book'), findsOneWidget);
      expect(find.text('Other book'), findsNothing);
      await tester.tap(find.text('Liked book'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Unsave item'), findsOneWidget);
      await tester.tap(find.byTooltip('Unsave item'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Save item'), findsOneWidget);
      expect(api.savedIds, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Student content stays visible above the bottom tabs', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: StudentHome(
          api: EmptyMarketplaceApi(),
          user: {'id': 1, 'name': 'Demo Student', 'email': 'demo@campus.test'},
          logout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find
          .byWidgetPredicate(
            (widget) =>
                widget is Image &&
                widget.image is AssetImage &&
                (widget.image as AssetImage).assetName ==
                    'assets/donut_logo.png',
          )
          .hitTestable(),
      findsOneWidget,
    );
    expect(tester.getCenter(find.text('Home')).dy, greaterThan(720));

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Demo Student').hitTestable(), findsOneWidget);
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('Log Out').hitTestable(), findsOneWidget);

    await tester.tap(find.byTooltip('New Listing'));
    await tester.pumpAndSettle();
    expect(find.text('Upload Images').hitTestable(), findsOneWidget);
    expect(find.text('Category'), findsOneWidget);
  });

  testWidgets(
    'Campus registration and verification are reachable from sign in',
    (tester) async {
      await tester.pumpWidget(const DonutApp());
      expect(find.text('Hi there!'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(2));

      await tester.tap(find.text("Don't have an account? Sign up"));
      await tester.pumpAndSettle();
      expect(find.text('Create your account'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(3));

      await tester.ensureVisible(find.text('Back to Sign In'));
      await tester.tap(find.text('Back to Sign In'));
      await tester.pumpAndSettle();
      expect(find.text('Verify campus email'), findsNothing);
      expect(find.text('Hi there!'), findsOneWidget);
    },
  );
}

class EmptyMarketplaceApi extends Api {
  @override
  Future<List<RowData>> rows(String path) async => [];
}

class LikedMarketplaceApi extends Api {
  final savedIds = <int>{};
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    final id = int.parse(path.split('/').last);
    if (method == 'POST') {
      savedIds.add(id);
    } else if (method == 'DELETE') {
      savedIds.remove(id);
    }
    return {'ok': true};
  }

  @override
  Future<List<RowData>> rows(String path) async => path == '/saved-listings'
      ? [
          for (final id in savedIds) {'id': id},
        ]
      : path == '/notifications'
      ? []
      : [
          {
            'id': 1,
            'title': 'Liked book',
            'description': 'A useful book',
            'meetup': 'Library',
            'seller_name': 'Seller',
            'seller': 12,
            'category': 'Books',
            'condition_name': 'New',
            'price': 20,
          },
          {
            'id': 2,
            'title': 'Other book',
            'category': 'Books',
            'condition_name': 'New',
            'price': 30,
          },
        ];
}

class ModerationTestApi extends Api {
  bool suspended = false;
  String? reason;
  @override
  Future<List<RowData>> rows(String path) async => [
    {
      'id': 1,
      'name': 'Student',
      'email': 'student@example.test',
      'role': 'STUDENT',
      'verified': true,
      'suspended': suspended,
    },
  ];
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    suspended = data!['suspended'] as bool;
    reason = data['reason'] as String?;
    return {'ok': true};
  }
}

class EditUserTestApi extends Api {
  RowData? saved;
  @override
  Future<List<RowData>> rows(String path) async => [
    {
      'id': 1,
      'name': saved?['name'] ?? 'Student',
      'email': saved?['email'] ?? 'student@student.tarc.edu.my',
      'role': 'STUDENT',
      'verified': true,
      'suspended': false,
    },
  ];
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    saved = data;
    return {'ok': true};
  }
}

class FailingCreateUserApi extends Api {
  int calls = 0;
  @override
  Future<List<RowData>> rows(String path) async => [];
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    calls++;
    throw const ApiException('This email is already registered.');
  }
}
