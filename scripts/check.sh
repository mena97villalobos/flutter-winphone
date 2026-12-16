#!/bin/bash
# The checks CI runs, also runnable at home in Git Bash: analyze, format, and the tests of winphone_ui and
# winphone_install, plain and as the phone (flutter.windows_phone needs the patched framework). FLUTTER and DART name the commands; at home on Windows:
#   FLUTTER=D:/src/flutter/bin/flutter.bat DART=D:/src/flutter/bin/dart.bat scripts/check.sh
set -euo pipefail
flutter="${FLUTTER:-flutter}"
dart="${DART:-dart}"
cd "$(dirname "$0")/../tools/flutter-winphone/winphone_ui"
"$flutter" pub get
(cd example && "$flutter" pub get)
"$flutter" analyze
"$dart" format --output=none --set-exit-if-changed lib test example/lib example/test
"$flutter" test
"$flutter" test --dart-define=flutter.windows_phone=true
(cd example && "$flutter" test)
cd ../winphone_install
"$flutter" pub get
"$flutter" analyze
"$dart" format --output=none --set-exit-if-changed lib test
"$flutter" test
"$flutter" test --dart-define=flutter.windows_phone=true
