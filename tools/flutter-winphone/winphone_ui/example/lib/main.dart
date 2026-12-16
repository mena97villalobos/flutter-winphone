import 'package:flutter/widgets.dart';
import 'package:winphone_ui/winphone_ui.dart';

import 'feedback_demo.dart';
import 'motion_demo.dart';
import 'nav_demo.dart';
import 'select_demo.dart';

void main() => runApp(const GalleryApp());

/// The gallery: a pivot of samples, a controls page and the two page
/// transitions, with the theme and accent switchable from the app bar.
class GalleryApp extends StatefulWidget {
  const GalleryApp({super.key});

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  Brightness _brightness = Brightness.dark;
  WinPhoneAccent _accent = WinPhoneAccent.cyan;

  @override
  Widget build(BuildContext context) {
    return WinPhoneApp(
      title: 'winphone_ui gallery',
      theme: WinPhoneThemeData(brightness: _brightness, accent: _accent.color),
      home: HomePage(
        accent: _accent,
        onAccentChanged: (WinPhoneAccent accent) => setState(() => _accent = accent),
        onToggleBrightness: () => setState(() {
          _brightness = _brightness == Brightness.dark ? Brightness.light : Brightness.dark;
        }),
      ),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key, required this.accent, required this.onAccentChanged, required this.onToggleBrightness});

  final WinPhoneAccent accent;
  final ValueChanged<WinPhoneAccent> onAccentChanged;
  final VoidCallback onToggleBrightness;

  void _openControls(BuildContext context) {
    Navigator.of(context).push(WinPhoneTurnstilePageRoute<void>(builder: (_) => const ControlsPage()));
  }

  void _openEntrance(BuildContext context) {
    Navigator.of(context).push(WinPhoneEntrancePageRoute<void>(builder: (_) => const EntrancePage()));
  }

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    const List<WinPhoneAccent> accents = WinPhoneAccent.values;
    return WinPhonePage(
      contentPadding: EdgeInsets.zero,
      body: WinPhonePivot(
        title: 'winphone_ui gallery',
        items: <WinPhonePivotItem>[
          WinPhonePivotItem(
            header: 'samples',
            child: ListView(
              padding: const EdgeInsets.only(bottom: WinPhoneThemeData.bottomPadding),
              children: <Widget>[
                WinPhoneListItem(
                  title: 'controls',
                  subtitle: 'button, toggle, check box, text box',
                  onTap: () => _openControls(context),
                ),
                WinPhoneListItem(
                  title: 'entrance',
                  subtitle: 'the slide-up page transition',
                  onTap: () => _openEntrance(context),
                ),
                WinPhoneListItem(
                  title: 'navigation',
                  subtitle: 'pivot, panorama, hub and app bars',
                  onTap: () =>
                      Navigator.of(context).push(WinPhoneTurnstilePageRoute<void>(builder: (_) => const NavDemoPage())),
                ),
                WinPhoneListItem(
                  title: 'motion',
                  subtitle: 'feathering, swivel and slide',
                  onTap: () =>
                      Navigator.of(context)
                          .push(WinPhoneTurnstilePageRoute<void>(builder: (_) => const MotionDemoPage())),
                ),
                WinPhoneListItem(
                  title: 'feedback',
                  subtitle: 'progress, message dialogs and glyphs',
                  onTap: () =>
                      Navigator.of(context)
                          .push(WinPhoneTurnstilePageRoute<void>(builder: (_) => const FeedbackDemoPage())),
                ),
                WinPhoneListItem(
                  title: 'selection',
                  subtitle: 'handles and the copy and paste menu',
                  onTap: () =>
                      Navigator.of(context)
                          .push(WinPhoneTurnstilePageRoute<void>(builder: (_) => const SelectDemoPage())),
                ),
                WinPhoneListItem(
                  title: theme.isDark ? 'light theme' : 'dark theme',
                  subtitle: 'switch the base theme',
                  onTap: onToggleBrightness,
                ),
                const WinPhoneListItem(title: 'disabled', subtitle: 'an item that does not respond', enabled: false),
              ],
            ),
          ),
          WinPhonePivotItem(
            header: 'type',
            child: ListView(
              padding: const EdgeInsets.only(bottom: WinPhoneThemeData.bottomPadding),
              children: <Widget>[
                _TypeSample('title1', theme.textTheme.title1),
                _TypeSample('extra large', theme.textTheme.extraLarge),
                _TypeSample('large', theme.textTheme.large),
                _TypeSample('group header', theme.textTheme.groupHeader),
                _TypeSample('title3', theme.textTheme.title3),
                _TypeSample('normal', theme.textTheme.normal),
                _TypeSample('subtle', theme.textTheme.subtle),
                _TypeSample('small', theme.textTheme.small),
                _TypeSample('accent', theme.textTheme.accent),
                _TypeSample('huge', theme.textTheme.huge, sample: 'Aa'),
              ],
            ),
          ),
          WinPhonePivotItem(
            header: 'accents',
            child: GridView.count(
              crossAxisCount: 4,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, WinPhoneThemeData.bottomPadding),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: <Widget>[
                for (final WinPhoneAccent a in accents)
                  GestureDetector(
                    onTap: () => onAccentChanged(a),
                    child: WinPhoneTilt(
                      child: ColoredBox(
                        color: a.color,
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Text(
                              a == accent ? '${a.name} *' : a.name,
                              style: theme.textTheme.small.copyWith(color: theme.pressedForeground, fontSize: 14),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      appBar: WinPhoneAppBar(
        buttons: <WinPhoneAppBarButton>[
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.next, label: 'controls', onPressed: () => _openControls(context)),
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.refresh, label: 'theme', onPressed: onToggleBrightness),
          WinPhoneAppBarButton(
            glyph: WinPhoneGlyph.add,
            label: 'accent',
            onPressed: () => onAccentChanged(accents[(accent.index + 1) % accents.length]),
          ),
        ],
        menuItems: <WinPhoneAppBarMenuItem>[
          WinPhoneAppBarMenuItem(text: 'Slide-up entrance', onPressed: () => _openEntrance(context)),
          WinPhoneAppBarMenuItem(text: 'Turnstile to controls', onPressed: () => _openControls(context)),
        ],
      ),
    );
  }
}

class _TypeSample extends StatelessWidget {
  const _TypeSample(this.name, this.style, {this.sample = 'windows phone'});

  final String name;
  final TextStyle style;
  final String sample;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('$name, ${style.fontSize}', style: theme.textTheme.small),
          Text(sample, style: style, maxLines: 1, softWrap: false, overflow: TextOverflow.clip),
        ],
      ),
    );
  }
}

class ControlsPage extends StatefulWidget {
  const ControlsPage({super.key});

  @override
  State<ControlsPage> createState() => _ControlsPageState();
}

class _ControlsPageState extends State<ControlsPage> {
  bool _wifi = true;
  bool _remember = false;
  bool? _sync;
  String _name = '';
  String _status = 'nothing saved yet';

  void _save() => setState(() => _status = 'saved "$_name"');

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    return WinPhonePage(
      appTitle: 'winphone_ui gallery',
      title: 'controls',
      body: ListView(
        padding: const EdgeInsets.only(bottom: WinPhoneThemeData.bottomPadding),
        children: <Widget>[
          WinPhoneToggleSwitch(
            header: 'Wi-Fi networking',
            value: _wifi,
            onChanged: (bool v) => setState(() => _wifi = v),
          ),
          WinPhoneCheckBox(
            label: 'remember me',
            value: _remember,
            onChanged: (bool? v) => setState(() => _remember = v ?? false),
          ),
          WinPhoneCheckBox(
            label: 'sync (three states)',
            tristate: true,
            value: _sync,
            onChanged: (bool? v) => setState(() => _sync = v),
          ),
          WinPhoneTextBox(header: 'Name', placeholder: 'type a name', onChanged: (String v) => _name = v),
          Row(
            children: <Widget>[
              WinPhoneButton(onPressed: _save, child: const Text('save')),
              const WinPhoneButton(onPressed: null, child: Text('disabled')),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(_status, style: theme.textTheme.subtle),
          ),
        ],
      ),
      appBar: WinPhoneAppBar(
        buttons: <WinPhoneAppBarButton>[
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.back, label: 'back', onPressed: () => Navigator.of(context).pop()),
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.check, label: 'save', onPressed: _save),
          WinPhoneAppBarButton(
            glyph: WinPhoneGlyph.close,
            label: 'clear',
            onPressed: () => setState(() => _status = 'nothing saved yet'),
          ),
        ],
      ),
    );
  }
}

class EntrancePage extends StatelessWidget {
  const EntrancePage({super.key});

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    return WinPhonePage(
      appTitle: 'winphone_ui gallery',
      title: 'entrance',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'The last page faded out, then this one slid up: the entrance transition. Use the back button to leave.',
              style: theme.textTheme.normal,
            ),
          ),
          WinPhoneButton(onPressed: () => Navigator.of(context).pop(), child: const Text('go back')),
        ],
      ),
    );
  }
}
