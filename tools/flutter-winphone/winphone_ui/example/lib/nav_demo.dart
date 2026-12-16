import 'package:flutter/widgets.dart';
import 'package:winphone_ui/winphone_ui.dart';

/// The navigation samples: a wrapping pivot, a panorama with a minimized app
/// bar, and a hub. Push it from the gallery with a turnstile route.
class NavDemoPage extends StatelessWidget {
  const NavDemoPage({super.key});

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(WinPhoneTurnstilePageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    return WinPhonePage(
      appTitle: 'winphone_ui gallery',
      title: 'navigation',
      body: ListView(
        padding: const EdgeInsets.only(bottom: WinPhoneThemeData.bottomPadding),
        children: <Widget>[
          WinPhoneListItem(
            title: 'pivot',
            subtitle: 'swipe past the last page to the first',
            onTap: () => _push(context, const PivotDemoPage()),
          ),
          WinPhoneListItem(
            title: 'panorama',
            subtitle: 'parallax layers and a minimized app bar',
            onTap: () => _push(context, const PanoramaDemoPage()),
          ),
          WinPhoneListItem(
            title: 'hub',
            subtitle: 'the Windows Phone 8.1 panorama',
            onTap: () => _push(context, const HubDemoPage()),
          ),
          WinPhoneListItem(
            title: 'short pivot',
            subtitle: 'headers that fit on the screen',
            onTap: () => _push(context, const PivotDemoPage(short: true)),
          ),
        ],
      ),
      appBar: WinPhoneAppBar(
        buttons: <WinPhoneAppBarButton>[
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.back, label: 'back', onPressed: () => Navigator.of(context).pop()),
        ],
        menuItems: <WinPhoneAppBarMenuItem>[WinPhoneAppBarMenuItem(text: 'Rotate for the side bar', onPressed: () {})],
      ),
    );
  }
}

class PivotDemoPage extends StatelessWidget {
  const PivotDemoPage({super.key, this.short = false});

  /// Headers short enough that the whole row fits on the screen.
  final bool short;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    Widget page(String text) => _textBlock(text, theme);
    return WinPhonePage(
      contentPadding: EdgeInsets.zero,
      body: WinPhonePivot(
        title: 'mail',
        items: <WinPhonePivotItem>[
          WinPhonePivotItem(header: 'all', child: page('Swipe right to wrap to the last page.')),
          WinPhonePivotItem(header: short ? 'new' : 'unread', child: page('The second page.')),
          WinPhonePivotItem(header: short ? 'old' : 'flagged', child: page('Swipe left to wrap to the first page.')),
        ],
      ),
    );
  }
}

class PanoramaDemoPage extends StatelessWidget {
  const PanoramaDemoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    return WinPhonePage(
      contentPadding: EdgeInsets.zero,
      body: WinPhonePanorama(
        title: 'gallery',
        nativeBackground: 'assets/panorama.jpg',
        background: Image.asset('assets/panorama.jpg', fit: BoxFit.cover),
        sections: <WinPhonePanoramaSection>[
          WinPhonePanoramaSection(
            header: 'recent',
            child: ListView(
              padding: const EdgeInsets.only(bottom: WinPhoneThemeData.bottomPadding),
              children: <Widget>[
                for (int i = 1; i <= 12; i++) WinPhoneListItem(title: 'item $i', subtitle: 'scrolls up and down'),
              ],
            ),
          ),
          WinPhonePanoramaSection(header: 'pictures', child: _textBlock('the second section', theme)),
          WinPhonePanoramaSection(header: 'settings', child: _textBlock('swipe on to wrap', theme)),
        ],
      ),
      appBar: WinPhoneAppBar(
        mode: WinPhoneAppBarMode.minimized,
        buttons: <WinPhoneAppBarButton>[
          WinPhoneAppBarButton(glyph: WinPhoneGlyph.back, label: 'back', onPressed: () => Navigator.of(context).pop()),
        ],
        menuItems: <WinPhoneAppBarMenuItem>[WinPhoneAppBarMenuItem(text: 'Settings', onPressed: () {})],
      ),
    );
  }
}

// WP8 text styles carry PhoneHorizontalMargin, 12 px on each side, inside the pivot's and
// panorama's item margins (docs/design-language.md). WP8.1 hub sections have no such margin.
Widget _textBlock(String text, WinPhoneThemeData theme) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: 12),
  child: Text(text, style: theme.textTheme.normal),
);

class HubDemoPage extends StatelessWidget {
  const HubDemoPage({super.key});

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    return WinPhonePage(
      contentPadding: EdgeInsets.zero,
      body: WinPhoneHub(
        header: 'people',
        nativeBackground: 'assets/panorama.jpg',
        background: Image.asset('assets/panorama.jpg', fit: BoxFit.cover),
        sections: <WinPhonePanoramaSection>[
          WinPhonePanoramaSection(
            header: 'RECENT',
            child: Text('the first section', style: theme.textTheme.normal),
          ),
          WinPhonePanoramaSection(
            header: 'WHAT\'S NEW',
            child: Text('the second section', style: theme.textTheme.normal),
          ),
          WinPhonePanoramaSection(
            header: 'ALL',
            child: Text('pans freely and wraps', style: theme.textTheme.normal),
          ),
        ],
      ),
    );
  }
}
