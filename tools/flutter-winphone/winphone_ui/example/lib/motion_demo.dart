import 'package:flutter/widgets.dart';
import 'package:winphone_ui/winphone_ui.dart';

// Run with: flutter run -t lib/motion_demo.dart
void main() => runApp(const MotionDemoApp());

/// A demo of the page and element transitions: feathered turnstile, swivel
/// and the four slides.
class MotionDemoApp extends StatelessWidget {
  const MotionDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const WinPhoneApp(title: 'winphone_ui motion', home: MotionDemoPage());
  }
}

class MotionDemoPage extends StatelessWidget {
  const MotionDemoPage({super.key});

  void _push(BuildContext context, Route<void> route) => Navigator.of(context).push(route);

  @override
  Widget build(BuildContext context) {
    return WinPhonePage(
      appTitle: 'winphone_ui motion',
      title: 'motion',
      body: ListView(
        padding: const EdgeInsets.only(bottom: WinPhoneThemeData.bottomPadding),
        children: <Widget>[
          WinPhoneFeather(
            child: WinPhoneListItem(
              title: 'feathered turnstile',
              subtitle: 'items turn one after another',
              onTap: () => _push(context, WinPhoneTurnstilePageRoute<void>(builder: (_) => const FeatherPage())),
            ),
          ),
          WinPhoneFeather(
            child: WinPhoneListItem(
              title: 'swivel',
              subtitle: 'a message box at the top',
              onTap: () => _push(context, WinPhoneSwivelRoute<void>(builder: (_) => const MessageBox())),
            ),
          ),
          for (final WinPhoneSlideDirection direction in WinPhoneSlideDirection.values)
            WinPhoneFeather(
              child: WinPhoneListItem(
                title: 'slide ${direction.name}',
                subtitle: 'the page slides ${direction.name} over this one',
                onTap: () => _push(
                  context,
                  WinPhoneSlidePageRoute<void>(
                    direction: direction,
                    builder: (_) => SlidePage(direction: direction),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class FeatherPage extends StatelessWidget {
  const FeatherPage({super.key});

  @override
  Widget build(BuildContext context) {
    return WinPhonePage(
      appTitle: 'winphone_ui motion',
      title: 'feather',
      body: ListView(
        padding: const EdgeInsets.only(bottom: WinPhoneThemeData.bottomPadding),
        children: <Widget>[
          for (int i = 1; i <= 8; i++)
            WinPhoneFeather(
              child: WinPhoneListItem(
                title: 'item $i',
                subtitle: i == 1 ? 'tap to go back' : 'turns after the one above',
                onTap: () => Navigator.of(context).pop(),
              ),
            ),
        ],
      ),
    );
  }
}

class MessageBox extends StatelessWidget {
  const MessageBox({super.key});

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    return SizedBox(
      width: double.infinity,
      child: ColoredBox(
        color: theme.chrome,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 32, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('swivel', style: theme.textTheme.large),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                child: Text(
                  'This box swivelled in about its middle. It swivels out when closed.',
                  style: theme.textTheme.normal,
                ),
              ),
              Row(
                children: <Widget>[
                  Expanded(
                    child: WinPhoneButton(onPressed: () => Navigator.of(context).pop(), child: const Text('ok')),
                  ),
                  Expanded(
                    child: WinPhoneButton(onPressed: () => Navigator.of(context).pop(), child: const Text('cancel')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SlidePage extends StatelessWidget {
  const SlidePage({super.key, required this.direction});

  final WinPhoneSlideDirection direction;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    return WinPhonePage(
      appTitle: 'winphone_ui motion',
      title: 'slide ${direction.name}',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'This page slid ${direction.name}. Going back slides it out the way it came.',
              style: theme.textTheme.normal,
            ),
          ),
          WinPhoneButton(onPressed: () => Navigator.of(context).pop(), child: const Text('go back')),
        ],
      ),
    );
  }
}
