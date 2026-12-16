import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:winphone_ui/winphone_ui.dart';

// Run with: flutter run -t lib/feedback_demo.dart
void main() => runApp(const FeedbackDemoApp());

/// A demo of progress, message dialogs, a rich list subtitle and the
/// settings and download glyphs.
class FeedbackDemoApp extends StatelessWidget {
  const FeedbackDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const WinPhoneApp(title: 'winphone_ui feedback', home: FeedbackDemoPage());
  }
}

class FeedbackDemoPage extends StatefulWidget {
  const FeedbackDemoPage({super.key});

  @override
  State<FeedbackDemoPage> createState() => _FeedbackDemoPageState();
}

class _FeedbackDemoPageState extends State<FeedbackDemoPage> {
  double _progress = 0.3;
  bool _busy = false;
  String _answer = 'no answer yet';
  Timer? _download;

  @override
  void dispose() {
    _download?.cancel();
    super.dispose();
  }

  void _step() => setState(() => _progress = _progress >= 1 ? 0 : (_progress + 0.1).clamp(0.0, 1.0));

  void _startDownload() {
    _download?.cancel();
    setState(() => _progress = 0);
    _download = Timer.periodic(const Duration(milliseconds: 200), (Timer timer) {
      _step();
      if (_progress >= 1) {
        timer.cancel();
      }
    });
  }

  Future<void> _ask() async {
    final String? answer = await showWinPhoneMessageDialog<String>(
      context,
      title: 'delete this message?',
      content: const Text('It goes from this phone and from the server.'),
      actions: (BuildContext context) => <Widget>[
        WinPhoneButton(onPressed: () => Navigator.of(context).pop('delete'), child: const Text('delete')),
        WinPhoneButton(onPressed: () => Navigator.of(context).pop('cancel'), child: const Text('cancel')),
      ],
    );
    if (mounted) {
      setState(() => _answer = answer ?? 'dismissed');
    }
  }

  Future<void> _tell() async {
    await showWinPhoneMessageDialog<void>(
      context,
      title: 'up to date',
      content: const Text('This app is the newest version.'),
      actions: (BuildContext context) => <Widget>[
        WinPhoneButton(onPressed: () => Navigator.of(context).pop(), child: const Text('ok')),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    return WinPhonePage(
      appTitle: 'winphone_ui gallery',
      title: 'feedback',
      body: ListView(
        padding: const EdgeInsets.only(bottom: WinPhoneThemeData.bottomPadding),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Text('downloading ${(_progress * 100).round()}%', style: theme.textTheme.subtle),
          ),
          WinPhoneProgressBar(value: _progress, semanticsLabel: 'downloading'),
          Row(
            children: <Widget>[
              WinPhoneButton(onPressed: _step, child: const Text('step')),
              WinPhoneButton(onPressed: _startDownload, child: const Text('run')),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Text(_busy ? 'working' : 'stopped', style: theme.textTheme.subtle),
          ),
          SizedBox(height: WinPhoneProgressDots.dotSize, child: _busy ? const WinPhoneProgressDots() : null),
          WinPhoneButton(
            onPressed: () => setState(() => _busy = !_busy),
            child: Text(_busy ? 'stop dots' : 'start dots'),
          ),
          WinPhoneListItem(
            title: 'Anna Smith',
            subtitleSpan: TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: 'lunch tomorrow? ',
                  style: TextStyle(color: theme.accent),
                ),
                const TextSpan(text: 'a rich subtitle'),
              ],
            ),
            onTap: _tell,
          ),
          WinPhoneListItem(title: 'ask', subtitle: _answer, onTap: _ask),
        ],
      ),
      appBar: WinPhoneAppBar(
        buttons: <WinPhoneAppBarButton>[
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.download, label: 'download', onPressed: _startDownload),
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.settings, label: 'settings', onPressed: _tell),
        ],
      ),
    );
  }
}
