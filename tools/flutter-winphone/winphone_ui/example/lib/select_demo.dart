import 'package:flutter/widgets.dart';
import 'package:winphone_ui/winphone_ui.dart';

/// Text selection in [WinPhoneTextBox]: long press or double tap a word, drag
/// the handles or the caret, and use the cut, copy, paste and select all menu.
///
/// Run it with `flutter run -t lib/select_demo.dart`.
void main() => runApp(const SelectDemoApp());

/// The demo app.
class SelectDemoApp extends StatelessWidget {
  /// Creates the demo app.
  const SelectDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return WinPhoneApp(
      title: 'winphone_ui selection',
      theme: WinPhoneThemeData.dark(accent: WinPhoneAccent.cobalt.color),
      home: const SelectDemoPage(),
    );
  }
}

/// The selection page, also opened from the gallery.
class SelectDemoPage extends StatelessWidget {
  /// Creates the selection page.
  const SelectDemoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const WinPhonePage(
      appTitle: 'winphone_ui',
      title: 'select',
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            _DemoBox(header: 'Long press a word', text: 'the quick brown fox jumps over the lazy dog'),
            _DemoBox(header: 'Paste here', text: ''),
            _DemoBox(header: 'Read only', text: 'select and copy, but no cut or paste', readOnly: true),
          ],
        ),
      ),
    );
  }
}

class _DemoBox extends StatefulWidget {
  const _DemoBox({required this.header, required this.text, this.readOnly = false});

  final String header;
  final String text;
  final bool readOnly;

  @override
  State<_DemoBox> createState() => _DemoBoxState();
}

class _DemoBoxState extends State<_DemoBox> {
  late final TextEditingController _controller = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return WinPhoneTextBox(controller: _controller, header: widget.header, readOnly: widget.readOnly);
  }
}
