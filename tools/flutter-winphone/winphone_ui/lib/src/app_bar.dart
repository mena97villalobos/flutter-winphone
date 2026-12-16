import 'package:flutter/widgets.dart';

import 'glyphs.dart';
import 'motion.dart';
import 'theme.dart';
import 'typography.dart';

/// An icon button for [WinPhoneAppBar].
@immutable
class WinPhoneAppBarButton {
  /// Creates an app bar button. [label] shows, lowercased, when the bar is
  /// expanded.
  const WinPhoneAppBarButton({required this.glyph, required this.label, required this.onPressed});

  /// The drawing inside the circle.
  final WinPhoneGlyph glyph;

  /// One short word.
  final String label;

  /// Called on tap. Null disables the button.
  final VoidCallback? onPressed;
}

/// A text menu item for [WinPhoneAppBar].
@immutable
class WinPhoneAppBarMenuItem {
  /// Creates a menu item. [text] is shown lowercased.
  const WinPhoneAppBarMenuItem({required this.text, required this.onPressed});

  /// The item's text, ideally 14 to 20 characters (S7).
  final String text;

  /// Called on tap. Null disables the item.
  final VoidCallback? onPressed;
}

/// How a portrait [WinPhoneAppBar] looks while collapsed (S7's Default and
/// Minimized modes).
enum WinPhoneAppBarMode {
  /// The 72 px bar with its circled buttons and the ellipsis (S7's Default).
  standard,

  /// A thin strip with only the ellipsis, which expands to the full bar with
  /// labels and menu items. Panoramas use it (docs/design-language.md
  /// sections 5.2 and 5.4, S6, S7, [verified: primary source]).
  minimized,
}

/// The Windows Phone application bar: circled icon buttons along the bottom
/// and an ellipsis that expands the bar.
///
/// Collapsed, the bar is 72 px tall in the chrome color (S7, S2). Tapping
/// the ellipsis slides the bar up to show each button's label and the text
/// menu items, all lowercased (docs/design-language.md section 5.4, S7,
/// [verified: primary source]). Tapping a button, a menu item, the ellipsis
/// again, the back button or anywhere outside the bar collapses it.
///
/// With [mode] set to [WinPhoneAppBarMode.minimized] the collapsed bar is a
/// [minimizedHeight] strip with only the ellipsis; tapping the strip expands
/// it to the full bar.
///
/// In landscape (the [MediaQuery] size wider than tall) the bar is a 72 px
/// column along the side, always full size whatever the [mode]
/// (docs/design-language.md sections 4 and 5.4, S7, [verified: primary
/// source]). The buttons stack
/// from the middle, the ellipsis sits at the top and the menu slides out
/// from the bar toward the page [inference].
///
/// Each button is a 48 x 48 icon with its glyph in the central 26 x 26 (S43,
/// [verified: primary source]); the circle's stroke is about 3 px, read off
/// the SDK's basecircle.png [inference from S39]. Pressed, the circle fills
/// with the foreground color, with no tilt, as the WP8.1 button template
/// does (docs/design-language.md section 5.5, S34). A bar holds one to four
/// buttons (S44, [verified: primary source]).
///
/// Place it at the bottom of a page in portrait and along the right edge in
/// landscape, over the content, as [WinPhonePage] does, so it grows over the
/// page.
class WinPhoneAppBar extends StatefulWidget {
  /// Creates an app bar.
  const WinPhoneAppBar({
    super.key,
    this.buttons = const <WinPhoneAppBarButton>[],
    this.menuItems = const <WinPhoneAppBarMenuItem>[],
    this.mode = WinPhoneAppBarMode.standard,
  });

  /// Up to four icon buttons, centered.
  final List<WinPhoneAppBarButton> buttons;

  /// Text items shown when the bar is expanded.
  final List<WinPhoneAppBarMenuItem> menuItems;

  /// Whether the collapsed portrait bar shows its buttons or only the
  /// ellipsis strip.
  final WinPhoneAppBarMode mode;

  /// Diameter of a button's circle: the 48 px icon (S43, [verified: primary
  /// source]).
  static const double circleDiameter = 48;

  /// Width and height of the glyph inside the circle: 26 (S43, [verified:
  /// primary source]).
  static const double glyphSize = 26;

  /// Width of the slot each button takes [inference].
  static const double buttonWidth = 96;

  /// Height of the collapsed minimized bar: 30 px. No source gives a number
  /// for it [inference].
  static const double minimizedHeight = 30;

  /// Width of the bar along the side in landscape: 72 px
  /// (docs/design-language.md section 4, S7, [verified: primary source]).
  static const double landscapeWidth = WinPhoneThemeData.appBarHeight;

  /// Whether a bar under [context] runs along the side: the [MediaQuery]
  /// size is wider than it is tall.
  static bool isLandscape(BuildContext context) {
    final Size size = MediaQuery.sizeOf(context);
    return size.width > size.height;
  }

  /// Height the collapsed bar takes at the bottom of a portrait page.
  double get collapsedHeight => mode == WinPhoneAppBarMode.minimized ? minimizedHeight : WinPhoneThemeData.appBarHeight;

  @override
  State<WinPhoneAppBar> createState() => _WinPhoneAppBarState();
}

class _WinPhoneAppBarState extends State<WinPhoneAppBar> with SingleTickerProviderStateMixin {
  late final AnimationController _expansion = AnimationController(vsync: this, duration: WinPhoneMotion.appBarDuration);
  late final CurvedAnimation _curved = CurvedAnimation(
    parent: _expansion,
    curve: WinPhoneMotion.enter,
    reverseCurve: WinPhoneMotion.exit.flipped,
  );
  bool _expanded = false;

  @override
  void dispose() {
    _curved.dispose();
    _expansion.dispose();
    super.dispose();
  }

  void _setExpanded(bool value) {
    if (_expanded == value) {
      return;
    }
    setState(() => _expanded = value);
    if (value) {
      _expansion.forward();
    } else {
      _expansion.reverse();
    }
  }

  void _run(VoidCallback? action) {
    _setExpanded(false);
    action?.call();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.buttons.length <= 4, 'An app bar holds at most four buttons.');
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final bool landscape = WinPhoneAppBar.isLandscape(context);
    return PopScope<Object?>(
      canPop: !_expanded,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop) {
          _setExpanded(false);
        }
      },
      child: TapRegion(
        onTapOutside: _expanded ? (_) => _setExpanded(false) : null,
        child: landscape ? _buildSide(theme) : _buildBottom(theme),
      ),
    );
  }

  TextStyle _labelStyle(WinPhoneThemeData theme) => theme.textTheme.normal.copyWith(fontSize: 16);

  Widget _ellipsis(WinPhoneThemeData theme, double height) {
    return Semantics(
      button: true,
      label: _expanded ? 'collapse app bar' : 'expand app bar',
      child: GestureDetector(
        key: const ValueKey<String>('winphone-app-bar-ellipsis'),
        behavior: HitTestBehavior.opaque,
        onTap: () => _setExpanded(!_expanded),
        child: SizedBox(
          width: 48,
          height: height,
          child: CustomPaint(painter: _EllipsisPainter(theme.foreground)),
        ),
      ),
    );
  }

  List<Widget> _buttons(WinPhoneThemeData theme, double width) {
    return <Widget>[
      for (final WinPhoneAppBarButton button in widget.buttons)
        _AppBarIconButton(
          button: button,
          width: width,
          labelStyle: _labelStyle(theme),
          expansion: _curved,
          onTap: () => _run(button.onPressed),
        ),
    ];
  }

  Widget _menuItem(WinPhoneThemeData theme, WinPhoneAppBarMenuItem item) {
    final TextStyle menuStyle = theme.textTheme.normal.copyWith(fontSize: WinPhoneFontSize.mediumLarge);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: item.onPressed == null ? null : () => _run(item.onPressed),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Text(
          item.text.toLowerCase(),
          style: item.onPressed == null ? menuStyle.copyWith(color: theme.disabled) : menuStyle,
        ),
      ),
    );
  }

  Widget _buildBottom(WinPhoneThemeData theme) {
    final bool minimized = widget.mode == WinPhoneAppBarMode.minimized;
    Widget row = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: _buttons(theme, WinPhoneAppBar.buttonWidth),
    );
    if (minimized) {
      row = ClipRect(
        child: AnimatedBuilder(
          animation: _curved,
          child: row,
          builder: (BuildContext context, Widget? child) {
            final double t = _curved.value;
            return IgnorePointer(
              ignoring: t == 0,
              child: ExcludeSemantics(
                excluding: t == 0,
                child: Align(
                  alignment: Alignment.topCenter,
                  heightFactor: t,
                  child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
                ),
              ),
            );
          },
        ),
      );
    }
    Widget strip = Stack(
      children: <Widget>[
        row,
        if (minimized)
          const SizedBox(height: WinPhoneAppBar.minimizedHeight)
        else if (widget.buttons.isEmpty)
          const SizedBox(height: WinPhoneThemeData.appBarHeight),
        Positioned(top: 0, right: 0, child: _ellipsis(theme, minimized ? WinPhoneAppBar.minimizedHeight : 36)),
      ],
    );
    if (minimized && !_expanded) {
      strip = GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _setExpanded(true), child: strip);
    }
    return ColoredBox(
      color: theme.chrome,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          strip,
          if (widget.menuItems.isNotEmpty)
            ClipRect(
              child: AnimatedBuilder(
                animation: _curved,
                builder: (BuildContext context, Widget? child) {
                  return Align(alignment: Alignment.topCenter, heightFactor: _curved.value, child: child);
                },
                child: Padding(
                  padding: const EdgeInsets.only(bottom: WinPhoneThemeData.margin),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final WinPhoneAppBarMenuItem item in widget.menuItems) _menuItem(theme, item),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSide(WinPhoneThemeData theme) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.menuItems.isNotEmpty)
          ClipRect(
            child: AnimatedBuilder(
              animation: _curved,
              builder: (BuildContext context, Widget? child) {
                return IgnorePointer(
                  ignoring: _curved.value == 0,
                  child: Align(alignment: Alignment.centerRight, widthFactor: _curved.value, child: child),
                );
              },
              child: ColoredBox(
                color: theme.chrome,
                child: IntrinsicWidth(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: WinPhoneThemeData.margin),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        for (final WinPhoneAppBarMenuItem item in widget.menuItems) _menuItem(theme, item),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ColoredBox(
          color: theme.chrome,
          child: SizedBox(
            width: WinPhoneAppBar.landscapeWidth,
            child: Stack(
              children: <Widget>[
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: _buttons(theme, WinPhoneAppBar.landscapeWidth),
                  ),
                ),
                Positioned(top: 0, right: 0, child: _ellipsis(theme, 36)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AppBarIconButton extends StatefulWidget {
  const _AppBarIconButton({
    required this.button,
    required this.width,
    required this.labelStyle,
    required this.expansion,
    required this.onTap,
  });

  final WinPhoneAppBarButton button;
  final double width;
  final TextStyle labelStyle;
  final Animation<double> expansion;
  final VoidCallback onTap;

  @override
  State<_AppBarIconButton> createState() => _AppBarIconButtonState();
}

class _AppBarIconButtonState extends State<_AppBarIconButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) {
      setState(() => _pressed = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final bool enabled = widget.button.onPressed != null;
    final Color stroke = enabled ? theme.foreground : theme.disabled;
    final bool pressed = enabled && _pressed;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.button.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _setPressed(true) : null,
        onTapUp: enabled ? (_) => _setPressed(false) : null,
        onTapCancel: enabled ? () => _setPressed(false) : null,
        onTap: enabled ? widget.onTap : null,
        child: SizedBox(
          width: widget.width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: (WinPhoneThemeData.appBarHeight - WinPhoneAppBar.circleDiameter) / 2,
                ),
                child: CustomPaint(
                  size: const Size.square(WinPhoneAppBar.circleDiameter),
                  painter: _CirclePainter(
                    glyph: widget.button.glyph,
                    stroke: stroke,
                    pressed: pressed,
                    background: theme.background,
                  ),
                ),
              ),
              ClipRect(
                child: AnimatedBuilder(
                  animation: widget.expansion,
                  builder: (BuildContext context, Widget? child) {
                    return Align(
                      alignment: Alignment.topCenter,
                      heightFactor: widget.expansion.value,
                      child: Opacity(opacity: widget.expansion.value.clamp(0.0, 1.0), child: child),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      widget.button.label.toLowerCase(),
                      style: widget.labelStyle.copyWith(color: stroke),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CirclePainter extends CustomPainter {
  _CirclePainter({required this.glyph, required this.stroke, required this.pressed, required this.background});

  final WinPhoneGlyph glyph;
  final Color stroke;
  final bool pressed;
  final Color background;

  // About 3 px in the SDK's basecircle.png (S39) [inference].
  static const double _strokeWidth = 3;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double radius = size.shortestSide / 2 - _strokeWidth / 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = pressed ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = _strokeWidth
        ..color = stroke,
    );
    final double side = size.width * WinPhoneAppBar.glyphSize / WinPhoneAppBar.circleDiameter;
    final Rect box = Rect.fromCenter(center: center, width: side, height: side);
    glyph.paint(
      canvas,
      box,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.square
        ..color = pressed ? background : stroke,
    );
  }

  @override
  bool shouldRepaint(_CirclePainter oldDelegate) {
    return oldDelegate.glyph != glyph ||
        oldDelegate.stroke != stroke ||
        oldDelegate.pressed != pressed ||
        oldDelegate.background != background;
  }
}

class _EllipsisPainter extends CustomPainter {
  _EllipsisPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()..color = color;
    for (int i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(size.width - 12 - i * 8, 14), 2, paint);
    }
  }

  @override
  bool shouldRepaint(_EllipsisPainter oldDelegate) => oldDelegate.color != color;
}
