import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  print('PLATFORM defaultTargetPlatform=${defaultTargetPlatform.name}');
  printFoldedBranch();
  runApp(const PlatformCheckApp());
}

// A release (AOT) build folds defaultTargetPlatform to a constant and drops the
// other cases, so only one of these strings is left in the compiled code.
void printFoldedBranch() {
  switch (defaultTargetPlatform) {
    case TargetPlatform.windowsPhone:
      print('PLATFORM branch kept: WPCHECK_WINDOWS_PHONE');
    case TargetPlatform.windows:
      print('PLATFORM branch kept: WPCHECK_WINDOWS');
    case TargetPlatform.android ||
        TargetPlatform.fuchsia ||
        TargetPlatform.iOS ||
        TargetPlatform.linux ||
        TargetPlatform.macOS:
      print('PLATFORM branch kept: WPCHECK_OTHER');
  }
}

class PlatformCheckApp extends StatelessWidget {
  const PlatformCheckApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Builder(
        builder: (BuildContext context) {
          final TargetPlatform themePlatform = Theme.of(context).platform;
          print('PLATFORM Theme.of(context).platform=${themePlatform.name}');
          return Scaffold(
            body: Center(
              child: Text(
                'defaultTargetPlatform: ${defaultTargetPlatform.name}\n'
                'Theme.of(context).platform: ${themePlatform.name}',
              ),
            ),
          );
        },
      ),
    );
  }
}
