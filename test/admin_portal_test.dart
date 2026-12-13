import 'package:donut/admin_web.dart';
import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class PortalApi extends Api {
  PortalApi(this.role);
  final String role;
  int logouts = 0;
  RowData? passwordChange;
  String adminName = 'Alex Tan';
  @override
  Future<dynamic> call(
    String path, {
    String method = 'GET',
    RowData? data,
  }) async {
    if (path == '/admin/profile') {
      if (method == 'PUT') {
        passwordChange = data;
        adminName = data!['name'] as String;
        return {'ok': true};
      }
      return {
        'name': adminName,
        'email': 'admin@example.test',
        'role': 'ADMIN',
      };
    }
    throw StateError('Unexpected request: $path');
  }

  @override
  Future<RowData> send(String path, [RowData? data]) async {
    if (path == '/login') {
      return {
        'token': 'token',
        'user': {'role': role},
      };
    }
    if (path == '/logout') logouts++;
    if (path == '/change-password') passwordChange = data;
    return {};
  }

  @override
  Future<List<RowData>> rows(String path) async => [];
}

void main() {
  testWidgets('Admin can view account details and change password', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = PortalApi('ADMIN');
    await tester.pumpWidget(AdminPortal(api: api));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Alex Tan'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    await tester.tap(find.byTooltip('Administrator account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('admin@example.test'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Administrator account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit Profile'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'New Admin');
    await tester.enterText(find.byType(TextField).at(1), 'current-password');
    await tester.enterText(find.byType(TextField).at(2), 'short');
    await tester.enterText(find.byType(TextField).at(3), 'short');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Use 12 to 128 characters for your new password.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField).at(2), 'new-password-long');
    await tester.enterText(find.byType(TextField).at(3), 'new-password-long');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(api.passwordChange?['newPassword'], 'new-password-long');
    expect(api.passwordChange?['name'], 'New Admin');
    expect(find.text('New Admin'), findsOneWidget);
    await tester.tap(find.byTooltip('Administrator account'));
    await tester.pumpAndSettle();
    expect(find.text('Dark Mode'), findsOneWidget);
    await tester.tap(find.text('Dark Mode'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );
    await tester.tap(find.widgetWithText(ListTile, 'Users'));
    await tester.pumpAndSettle();
    expect(find.text('User Management'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Admin can sign in and use desktop navigation', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(AdminPortal(api: PortalApi('ADMIN')));
    await tester.enterText(find.byType(TextField).first, 'admin@example.test');
    await tester.enterText(find.byType(TextField).last, 'password');
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('ADMIN PORTAL'), findsWidgets);
    await tester.tap(find.widgetWithText(ListTile, 'Users'));
    await tester.pumpAndSettle();
    expect(find.text('User Management'), findsOneWidget);
    expect(
      tester.getTopLeft(find.widgetWithText(ListTile, 'Categories')).dy,
      greaterThan(tester.getTopLeft(find.widgetWithText(ListTile, 'Users')).dy),
    );
    expect(
      tester.getTopLeft(find.widgetWithText(ListTile, 'Categories')).dy,
      lessThan(tester.getTopLeft(find.widgetWithText(ListTile, 'Listings')).dy),
    );
    await tester.tap(find.widgetWithText(ListTile, 'Categories'));
    await tester.pumpAndSettle();
    expect(find.text('Category Management'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Condition Rates'));
    await tester.pumpAndSettle();
    expect(find.text('Condition Rate Management'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Listings'));
    await tester.pumpAndSettle();
    expect(find.text('Listing Monitoring'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Transactions'));
    await tester.pumpAndSettle();
    expect(find.text('Transaction Monitoring'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Exchanges'));
    await tester.pumpAndSettle();
    expect(find.text('Exchange Management'), findsOneWidget);
    expect(find.byTooltip('Create exchange item'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Admin tables show record IDs and actions', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(AdminPortal(api: TableApi()));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Users'));
    await tester.pumpAndSettle();
    expect(find.text('101'), findsOneWidget);
    expect(find.text('CREATED DATE'), findsOneWidget);
    expect(find.text('LAST LOGIN'), findsOneWidget);
    expect(find.text('2026-11-01 09:30'), findsOneWidget);
    expect(find.byTooltip('Suspend user'), findsOneWidget);
    expect(find.byTooltip('Delete user'), findsNothing);
    final userWidth = tester.getSize(find.byType(AdminTable)).width;
    await tester.drag(
      find.byKey(const ValueKey('admin-horizontal-scrollview')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('View user'));
    await tester.pumpAndSettle();
    expect(find.text('User details'), findsOneWidget);
    final fields = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField));
    expect(fields.evaluate().length, 2);
    expect(fields.evaluate().where((e) => !(e.widget as TextField).readOnly), isEmpty);
    expect(find.text('Save'), findsNothing);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Listings'));
    await tester.pumpAndSettle();
    expect(find.text('202'), findsOneWidget);
    expect(find.text('CATEGORY'), findsOneWidget);
    expect(find.text('DATE CREATED'), findsOneWidget);
    expect(find.text('Electronics'), findsOneWidget);
    expect(find.text('2026-11-28 14:20'), findsOneWidget);
    await tester.tap(find.text('CATEGORY'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Electronics');
    await tester.pumpAndSettle();
    expect(find.text('202'), findsOneWidget);
    expect(tester.getSize(find.byType(AdminTable)).width, userWidth);
    await tester.tap(find.widgetWithText(ListTile, 'Transactions'));
    await tester.pumpAndSettle();
    expect(find.text('303'), findsOneWidget);
    expect(tester.getSize(find.byType(AdminTable)).width, userWidth);
    tester.view.physicalSize = const Size(1100, 800);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AdminTable)).width, lessThan(userWidth));
    expect(find.text('303'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('User status filters and pagination work together', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(AdminPortal(api: FilterApi()));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Users'));
    await tester.pumpAndSettle();
    expect(find.text('Showing results 1 to 10 of 12'), findsOneWidget);
    expect(find.text('All (12)'), findsOneWidget);
    expect(find.text('Verified (10)'), findsOneWidget);
    expect(find.byTooltip('Create User'), findsOneWidget);
    await tester.tap(find.byTooltip('Next page'));
    await tester.pumpAndSettle();
    expect(find.text('Showing results 11 to 12 of 12'), findsOneWidget);
    expect(find.text('User 12'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Suspended (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Showing results 1 to 1 of 1'), findsOneWidget);
    expect(find.text('User 12'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Unverified (1)'));
    await tester.pumpAndSettle();
    expect(find.text('User 11'), findsOneWidget);
    expect(find.text('User 12'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Verified (10)'));
    await tester.pumpAndSettle();
    expect(find.text('Showing results 1 to 10 of 10'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'User 3');
    await tester.pumpAndSettle();
    expect(find.text('All (1)'), findsOneWidget);
    expect(find.text('Verified (1)'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(DataTable),
        matching: find.text('User 3'),
      ),
      findsOneWidget,
    );
    expect(find.text('Showing results 1 to 1 of 1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Sorting covers all filtered rows and uses numeric prices and IDs',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1900, 1000);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(AdminPortal(api: SortApi()));
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Users'));
      await tester.pumpAndSettle();
      expect(find.text('Go'), findsNothing);
      await tester.tap(find.text('ID'));
      await tester.pumpAndSettle();
      expect(find.text('User 1'), findsOneWidget);
      await tester.tap(find.text('ID'));
      await tester.pumpAndSettle();
      expect(find.text('User 12'), findsOneWidget);
      expect(find.text('User 1'), findsNothing);
      await tester.tap(find.byTooltip('Next page'));
      await tester.pumpAndSettle();
      expect(find.text('User 1'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Listings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PRICE'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Low price')).dy,
        lessThan(tester.getTopLeft(find.text('High price')).dy),
      );
      await tester.tap(find.text('PRICE'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('High price')).dy,
        lessThan(tester.getTopLeft(find.text('Low price')).dy),
      );
      await tester.tap(find.widgetWithText(ListTile, 'Transactions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PRICE'));
      await tester.pumpAndSettle();
      expect(
        tester.getTopLeft(find.text('Low price')).dy,
        lessThan(tester.getTopLeft(find.text('High price')).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Narrow admin keeps the table layout and product photos', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(700, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(AdminPortal(api: TableApi()));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Listings'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminTable), findsOneWidget);
    expect(find.text('PHOTO'), findsOneWidget);
    expect(find.byType(ItemPhoto), findsOneWidget);
    expect(find.byType(AdminDonutMark), findsOneWidget);
    await tester.tap(find.byTooltip('Transactions'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminTable), findsOneWidget);
    expect(find.text('PHOTO'), findsOneWidget);
    expect(find.byType(ItemPhoto), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'Navigation collapses and expands without resetting the current page',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1400, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(AdminPortal(api: TableApi()));
      await tester.tap(find.text('Sign In'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Users'));
      await tester.pumpAndSettle();
      expect(find.text('User Management'), findsOneWidget);
      await tester.tap(find.byTooltip('Collapse navigation'));
      await tester.pumpAndSettle();
      expect(find.byType(AdminDonutMark), findsOneWidget);
      expect(find.text('User Management'), findsOneWidget);
      expect(find.byTooltip('Listings'), findsOneWidget);
      await tester.tap(find.byTooltip('Listings'));
      await tester.pumpAndSettle();
      expect(find.text('Listing Monitoring'), findsOneWidget);
      await tester.tap(find.byTooltip('Expand navigation'));
      await tester.pumpAndSettle();
      expect(find.byType(AdminLogo), findsOneWidget);
      expect(find.text('Listing Monitoring'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('Admin table horizontal scrollbar can be dragged', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(700, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(AdminPortal(api: TableApi()));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Users'));
    await tester.pumpAndSettle();
    final scroller = find.byKey(const ValueKey('admin-horizontal-scrollview'));
    final controller = tester
        .widget<SingleChildScrollView>(scroller)
        .controller!;
    expect(controller.offset, 0);
    expect(controller.position.maxScrollExtent, greaterThan(0));
    final bar = tester.getRect(
      find.byKey(const ValueKey('admin-horizontal-scrollbar')),
    );
    await tester.dragFrom(
      Offset(bar.left + 60, bar.bottom - 4),
      const Offset(260, 0),
    );
    await tester.pumpAndSettle();
    expect(controller.offset, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
  testWidgets('Student account is refused by the portal', (tester) async {
    final api = PortalApi('STUDENT');
    await tester.pumpWidget(AdminPortal(api: api));
    await tester.tap(find.text('Sign In'));
    await tester.pumpAndSettle();
    expect(
      find.text('Please sign in with an administrator account.'),
      findsOneWidget,
    );
    expect(api.token, isNull);
    expect(api.logouts, 1);
  });
}

class TableApi extends PortalApi {
  TableApi() : super('ADMIN');
  @override
  Future<List<RowData>> rows(String path) async {
    if (path == '/admin/users') {
      return [
        {
          'id': 101,
          'name': 'Sample User',
          'email': 'sample@student.tarc.edu.my',
          'role': 'STUDENT',
          'verified': true,
          'suspended': false,
          'created_at': '2026-11-01T09:30:00',
          'last_login_at': null,
        },
      ];
    }
    if (path == '/listings?view=admin') {
      return [
        {
          'id': 202,
          'title': 'CASIO SCIENTIFIC CALCULATOR CLASSWIZ FX-570EX WITH LONG PRODUCT NAME',
          'seller_name': 'Sample User',
          'category': 'Electronics',
          'created_at': '2026-11-28T14:20:00',
          'price': 25,
          'status': 'Available',
        },
      ];
    }
    if (path == '/requests?admin=true') {
      return [
        {
          'id': 303,
          'title': 'CASIO SCIENTIFIC CALCULATOR CLASSWIZ FX-570EX WITH LONG PRODUCT NAME',
          'buyer_name': 'Buyer',
          'seller_name': 'Sample User',
          'price': 25,
          'status': 'Pending',
          'created_at': '2026-11-28',
        },
      ];
    }
    return [];
  }
}

class FilterApi extends PortalApi {
  FilterApi() : super('ADMIN');
  @override
  Future<List<RowData>> rows(String path) async {
    if (path != '/admin/users') return [];
    return [
      for (var i = 1; i <= 12; i++)
        {
          'id': i,
          'name': 'User $i',
          'email': 'user$i@student.tarc.edu.my',
          'role': 'STUDENT',
          'verified': i != 11,
          'suspended': i == 12,
        },
    ];
  }
}

class SortApi extends FilterApi {
  @override
  Future<List<RowData>> rows(String path) async {
    if (path == '/listings?view=admin') {
      return [
        {
          'id': 10,
          'title': 'High price',
          'seller_name': 'Student',
          'price': 100,
          'status': 'Available',
        },
        {
          'id': 2,
          'title': 'Low price',
          'seller_name': 'Student',
          'price': 9,
          'status': 'Available',
        },
      ];
    }
    if (path == '/requests?admin=true') {
      return [
        {
          'id': 10,
          'title': 'High price',
          'buyer_name': 'Buyer',
          'seller_name': 'Seller',
          'price': 100,
          'status': 'Completed',
          'created_at': '2026-11-02',
        },
        {
          'id': 2,
          'title': 'Low price',
          'buyer_name': 'Buyer',
          'seller_name': 'Seller',
          'price': 9,
          'status': 'Completed',
          'created_at': '2026-11-01',
        },
      ];
    }
    return super.rows(path);
  }
}
