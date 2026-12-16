import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:platform_check/main.dart';

const bool windowsPhoneDefine = bool.fromEnvironment('flutter.windows_phone');

void main() {
  testWidgets('the app sees the platform the define selects', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PlatformCheckApp());
    final BuildContext context = tester.element(find.byType(Scaffold));
    final TargetPlatform expected = windowsPhoneDefine
        ? TargetPlatform.windowsPhone
        : TargetPlatform.android;
    print(
      'PLATFORM define=$windowsPhoneDefine '
      'defaultTargetPlatform=${defaultTargetPlatform.name} '
      'Theme.of(context).platform=${Theme.of(context).platform.name}',
    );
    expect(defaultTargetPlatform, expected);
    expect(Theme.of(context).platform, expected);
  });
}
