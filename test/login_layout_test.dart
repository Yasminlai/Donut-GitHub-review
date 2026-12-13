import 'package:donut/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Login links are aligned and have no pressed background', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const DonutApp());
    await tester.pumpAndSettle();
    final password = tester.getRect(find.byType(TextField).at(1));
    final forgot = tester.getRect(find.text('Forgot password?'));
    final signUp = tester.getRect(find.text("Don't have an account? Sign up"));
    final contact = tester.getRect(find.text('Contact Admin'));
    expect(forgot.left, closeTo(password.left, 2));
    expect(forgot.top - password.bottom, inInclusiveRange(0, 20));
    expect(contact.top, greaterThan(signUp.bottom));
    final forgotButton = tester.widget<TextButton>(
      find.widgetWithText(TextButton, 'Forgot password?'),
    );
    expect(
      forgotButton.style!.overlayColor!.resolve({WidgetState.pressed}),
      Colors.transparent,
    );
    final theme = Theme.of(tester.element(find.text('Hi there!')));
    expect(
      theme.textButtonTheme.style!.overlayColor!.resolve({WidgetState.pressed}),
      Colors.transparent,
    );
    expect(
      theme.outlinedButtonTheme.style!.overlayColor!.resolve({
        WidgetState.pressed,
      }),
      Colors.transparent,
    );
  });
}
