import 'package:flutter/widgets.dart';

import 'app_bar.dart';
import 'margin.dart';
import 'routes.dart';
import 'scale.dart';
import 'theme.dart';

/// An app with the Windows Phone look: a [WidgetsApp] that puts a
/// [WinPhoneTheme] above every route, uses the theme's body text style, and
/// opens named routes and [home] with the turnstile transition. Pages are laid
/// out in the 480-wide design space ([WinPhoneScale]).
class WinPhoneApp extends StatelessWidget {
  /// Creates an app.
  const WinPhoneApp({
    super.key,
    this.theme,
    this.home,
    this.routes = const <String, WidgetBuilder>{},
    this.initialRoute,
    this.onGenerateRoute,
    this.navigatorKey,
    this.title = '',
    this.debugShowCheckedModeBanner = true,
    this.designWidth = 480,
  });

  /// The theme. Null means [WinPhoneThemeData.dark] with the cyan accent.
  final WinPhoneThemeData? theme;

  /// The first page.
  final Widget? home;

  /// Named pages.
  final Map<String, WidgetBuilder> routes;

  /// The route to open first, if not [home].
  final String? initialRoute;

  /// Builds routes that [routes] does not name.
  final RouteFactory? onGenerateRoute;

  /// Key of the app's navigator.
  final GlobalKey<NavigatorState>? navigatorKey;

  /// The app's title for the operating system.
  final String title;

  /// Whether to show the debug banner.
  final bool debugShowCheckedModeBanner;

  /// The [WinPhoneScale.designWidth]; null lays pages out in the screen's own
  /// logical pixels.
  final double? designWidth;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData data = theme ?? WinPhoneThemeData.dark();
    return WidgetsApp(
      color: data.accent,
      title: title,
      home: home,
      routes: routes,
      initialRoute: initialRoute,
      onGenerateRoute: onGenerateRoute,
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: debugShowCheckedModeBanner,
      textStyle: data.textTheme.normal,
      pageRouteBuilder: <T>(RouteSettings settings, WidgetBuilder builder) {
        return WinPhoneTurnstilePageRoute<T>(settings: settings, builder: builder);
      },
      builder: (BuildContext context, Widget? child) {
        return WinPhoneScale(
          designWidth: designWidth,
          child: WinPhoneTheme(
            data: data,
            child: ColoredBox(color: data.background, child: child ?? const SizedBox.shrink()),
          ),
        );
      },
    );
  }
}

/// A Windows Phone page: a small uppercase application title over a large
/// lowercase page title, the content, and an optional app bar.
///
/// Margins follow the WP8 project templates of Visual Studio 2015 (S38,
/// WP80 DataboundApp MainPage.xaml:44-50, [verified: primary source]): a
/// title panel with the margin 12, 17, 0, 28; the application title in the
/// Normal style, whose 12 px side margins put it 24 px in; the page title
/// in the Title1 style with the margin 9, -7, 0, 0; and the content in a
/// 12, 0, 12, 0 margin.
///
/// In portrait the app bar sits at the bottom and the content stops above
/// it: [WinPhoneAppBar.collapsedHeight] for a [WinPhoneAppBar] (72 px, or
/// the minimized strip), 72 px for any other widget. In landscape (the
/// [MediaQuery] size wider than tall) the bar runs down the right edge and
/// the content stops 72 px from the right instead (docs/design-language.md
/// section 4, S7, [verified: primary source]; the right edge is
/// [inference]). The bar draws
/// over the page when it expands.
///
/// While the on-screen keyboard is up, the page keeps its height and pans up
/// inside the space above the keyboard, title and all, until the focused
/// field shows. Windows Phone 7's Silverlight frame did the same with a
/// TranslateTransform on the root frame (https://learn.microsoft.com/en-gb/archive/blogs/jaimer/guessing-if-the-sip-is-visible-in-a-windows-phone-application,
/// about 2010, [community claim]); that WP8 keeps it is [inference]. The
/// keyboard covers a bottom app bar.
class WinPhonePage extends StatelessWidget {
  /// Creates a page.
  const WinPhonePage({
    super.key,
    this.appTitle,
    this.title,
    required this.body,
    this.appBar,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 12),
  });

  /// The application title, shown uppercased.
  final String? appTitle;

  /// The page title, shown lowercased in the Title1 style.
  final String? title;

  /// The content.
  final Widget body;

  /// An app bar, usually a [WinPhoneAppBar]: at the bottom in portrait, down
  /// the right edge in landscape.
  final Widget? appBar;

  /// Space around [body]. Use [EdgeInsets.zero] for a [WinPhonePivot], which
  /// sets its own margins.
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final double keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final Widget? bar = appBar;
    final bool side = bar != null && WinPhoneAppBar.isLandscape(context);
    final double bottomBar = bar == null || side
        ? 0
        : bar is WinPhoneAppBar
        ? bar.collapsedHeight
        : WinPhoneThemeData.appBarHeight;
    final double sideBar = side ? WinPhoneAppBar.landscapeWidth : 0;
    return ColoredBox(
      color: theme.background,
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            right: sideBar,
            bottom: keyboard > bottomBar ? keyboard : bottomBar,
            // The page keeps the height it has without the keyboard and pans up inside what the
            // keyboard leaves, so a focused field low on the page can push the title off screen.
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints visible) => SingleChildScrollView(
                physics: const ClampingScrollPhysics(),
                child: SizedBox(
                  height: visible.maxHeight + (keyboard > bottomBar ? keyboard - bottomBar : 0),
                  child: _content(theme, side, bottomBar),
                ),
              ),
            ),
          ),
          if (bar != null && side)
            Positioned(top: 0, bottom: 0, right: 0, child: SafeArea(left: false, child: bar))
          else if (bar != null)
            Positioned(left: 0, right: 0, bottom: 0, child: SafeArea(top: false, child: bar)),
        ],
      ),
    );
  }

  Widget _content(WinPhoneThemeData theme, bool side, double bottomBar) {
    return SafeArea(
      right: !side,
      bottom: bottomBar == 0,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (appTitle != null || title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 17, 0, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (appTitle != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: WinPhoneThemeData.margin),
                      child: Text(appTitle!.toUpperCase(), style: theme.textTheme.normal, maxLines: 1),
                    ),
                  if (title != null)
                    XamlMargin(
                      margin: const EdgeInsets.fromLTRB(9, -7, 0, 0),
                      child: Text(title!.toLowerCase(), style: theme.textTheme.title1, maxLines: 1, softWrap: false),
                    ),
                ],
              ),
            ),
          Expanded(
            child: Padding(padding: contentPadding, child: body),
          ),
        ],
      ),
    );
  }
}
