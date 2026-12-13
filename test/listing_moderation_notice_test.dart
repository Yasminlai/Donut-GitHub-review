import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ListingModerationApi extends Api {
  String status = 'Available';
  String? removedReason;
  String? restoredReason;
  String? removedBy;
  bool read = false;
  @override
  Future<List<RowData>> rows(String path) async {
    if (path == '/listings?view=admin')
      return [
        {
          'id': 7,
          'title': 'Desk',
          'seller': 2,
          'seller_name': 'Ben',
          'category': 'Furniture',
          'price': 35,
          'status': status,
          if (status == 'Removed') 'removed_by': removedBy,
        },
      ];
    if (path == '/notifications')
      return [
        {
          'id': 10,
          'listing_action_id': 5,
          'listing_id': 7,
          'listing_title': 'Desk',
          'listing_action': 'Removed',
          'listing_reason': 'Incorrect information',
          'moderator_name': 'Alex',
          'message': 'An administrator removed your listing. Reason: Incorrect information',
          'created_at': '2026-12-09T10:00:00',
          'is_read': read,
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
    if (path == '/listings/7' && method == 'DELETE') {
      removedReason = data?['reason'] as String?;
      status = 'Removed';
      removedBy = 'Admin';
    }
    return {'ok': true};
  }

  @override
  Future<RowData> send(String path, [RowData? data]) async {
    if (path == '/admin/listings/7/restore') {
      restoredReason = data?['reason'] as String?;
      status = 'Available';
    }
    if (path == '/notifications/10/read') read = true;
    return {'ok': true};
  }
}

void main() {
  testWidgets('Admin cannot restore an item removed by its owner', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = ListingModerationApi()
      ..status = 'Removed'
      ..removedBy = 'Owner';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Moderation(api: api, users: false, forceDesktop: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Removed by owner'), findsOneWidget);
    expect(find.byTooltip('Restore listing'), findsNothing);
  });
  testWidgets('Admin must give a reason when removing and restoring', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1500, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = ListingModerationApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Moderation(api: api, users: false, forceDesktop: true),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove listing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove Listing').last);
    await tester.pumpAndSettle();
    expect(find.text('Please enter a reason.'), findsOneWidget);
    expect(api.removedReason, isNull);
    await tester.ensureVisible(find.text('Unreasonable price'));
    await tester.tap(find.text('Unreasonable price'));
    expect(
      tester.widget<TextField>(find.byType(TextField).last).controller?.text,
      'Unreasonable price',
    );
    await tester.enterText(
      find.byType(TextField).last,
      'Incorrect information',
    );
    await tester.tap(find.text('Remove Listing').last);
    await tester.pumpAndSettle();
    expect(api.removedReason, 'Incorrect information');
    expect(find.byTooltip('Remove listing'), findsNothing);
    await tester.tap(find.byTooltip('Restore listing'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore Listing'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a reason.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Information verified');
    await tester.tap(find.text('Restore Listing'));
    await tester.pumpAndSettle();
    expect(api.restoredReason, 'Information verified');
    expect(tester.takeException(), isNull);
  });

  testWidgets('Seller opens listing moderation notice with item and reason', (
    tester,
  ) async {
    final api = ListingModerationApi();
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationsPage(api: api, user: const {'id': 2}),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.textContaining('An administrator removed your listing'),
    );
    await tester.pumpAndSettle();
    expect(api.read, isTrue);
    expect(find.text('Listing Update'), findsOneWidget);
    expect(find.text('Desk'), findsOneWidget);
    expect(find.text('Listing ID: 7'), findsOneWidget);
    expect(find.text('Incorrect information'), findsOneWidget);
    expect(find.text('Administrator Alex'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
