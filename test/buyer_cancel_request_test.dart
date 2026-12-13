import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class CancelApi extends Api {
  CancelApi(this.status);
  String status;
  String? sentPath;
  @override
  Future<List<RowData>> rows(String path) async => [{
    'id': 38, 'title': 'Desk', 'buyer': 14, 'seller': 38,
    'buyer_name': 'Buyer', 'seller_name': 'Seller', 'status': status,
    'price': 35, 'meetup': 'Arena',
  }];
  @override
  Future<RowData> send(String path, [RowData? data]) async {
    sentPath = path;
    status = 'Cancelled';
    return {};
  }
}

void main() {
  testWidgets('Buyer can confirm cancellation of a pending request', (tester) async {
    final api = CancelApi('Pending');
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Records(api: api, user: const {'id': 14}))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel Request'));
    await tester.pumpAndSettle();
    expect(api.sentPath, isNull);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.sentPath, '/requests/38/cancel');
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('Cancel Request'), findsNothing);
  });
  testWidgets('Seller and approved buyer cannot cancel', (tester) async {
    for (final scenario in [(38, 'Pending'), (14, 'Approved')]) {
      final api = CancelApi(scenario.$2);
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Records(api: api, user: {'id': scenario.$1}))));
      await tester.pumpAndSettle();
      expect(find.text('Cancel Request'), findsNothing);
    }
  });
}
