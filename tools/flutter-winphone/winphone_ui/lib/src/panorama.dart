import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import 'app_bar.dart';
import 'margin.dart';
import 'native_background.dart';
import 'scale.dart';
import 'theme.dart';
import 'typography.dart';

/// One section of a [WinPhonePanorama] or a [WinPhoneHub].
@immutable
class WinPhonePanoramaSection {
  /// Creates a section with an optional [header], shown as given.
  const WinPhonePanoramaSection({this.header, required this.child});

  /// The section title above the content, or null for none.
  final String? header;

  /// The section content. It may scroll vertically, but should not scroll
  /// sideways (S6).
  final Widget child;
}

/// A Windows Phone 8 panorama: one wide horizontal canvas behind a huge
/// title, with sections that pan sideways and wrap from the last to the
/// first.
///
/// The background and the title move slower than the sections, at speeds the
/// WP8 Panorama works out from widths (Microsoft.Phone.dll, the PanRate
/// getters of PanningBackgroundLayer and PanningTitleLayer, read as IL,
/// [verified: primary source]): see [layerRate]. Section titles move with
/// their sections, as S6 and the PanoramaItem template have it for sections
/// no wider than the screen [verified: primary source]. Over the turn from
/// the last section back to the first, the background and the title slide
/// back to where they started [inference]. Each section is [sectionWidth]
/// wide, so the next one peeks in at the right.
///
/// The sizes are the WP8 Panorama and PanoramaItem templates in
/// Microsoft.Phone.dll (S37, generic.xaml:118-165, [verified: primary
/// source]): the title in Segoe WP Light at 170 with a character spacing of
/// -35 and the margin 10, -34, 0, 0, in a row as tall as the title, with the
/// sections below it; each section with a 12 px left margin, and its title
/// in Semilight 66 with a character spacing of -35 and the margin
/// 12, -2, 0, 38.
///
/// Microsoft's rules (S6): at most five sections, a dark, soft background
/// 480 to 1024 px wide, a minimized app bar ([WinPhoneAppBarMode.minimized]),
/// and portrait only. Widgets cannot lock the orientation, so lock it in the
/// app; in a landscape box the panorama lays out at that box's size.
///
/// [initialIndex] and [onChanged] let an app put the reader back on the last
/// section they visited, as S6 asks.
class WinPhonePanorama extends StatelessWidget {
  /// Creates a panorama.
  const WinPhonePanorama({
    super.key,
    this.title,
    this.background,
    this.backgroundWidth,
    this.nativeBackground,
    required this.sections,
    this.initialIndex = 0,
    this.onChanged,
  }) : assert(sections.length > 0 && sections.length <= maxSections, 'A panorama holds one to five sections.'),
       assert(initialIndex >= 0 && initialIndex < sections.length);

  /// The huge title across the top, shown as given.
  final String? title;

  /// The image or decoration behind everything, laid out [backgroundWidth]
  /// wide and as tall as the panorama.
  final Widget? background;

  /// How wide the background is laid out, in WP8 pixels, which also sets how
  /// fast it moves (see [layerRate]). For an image, give its width in pixels,
  /// as the WP8 Panorama did; S6 asks for 480 to 1024. When null: the width of
  /// [nativeBackground]'s image once the runner has loaded it, otherwise the
  /// width of all the sections, which is what the WP8 Panorama gave a gradient
  /// (Panorama.UpdateBackground, [verified: primary source]). The layer is
  /// widened if needed so that it still covers the screen at the last section
  /// [inference].
  final double? backgroundWidth;

  /// An asset image that the Windows Phone runner draws and moves under the
  /// frame, much faster than [background] on the phone's software renderer.
  /// It covers the same box as [background], centred, as [BoxFit.cover]
  /// draws it.
  ///
  /// [background] is drawn instead until the runner has loaded the image,
  /// while the page turns in or out or lies under another page, and where no
  /// runner answers. Give [background] the same image with [BoxFit.cover] so
  /// the swap does not show, or a plain colour to keep those frames fast.
  ///
  /// When the page moves without rebuilding the panorama, as [WinPhonePage]
  /// does for the keyboard, the image follows a frame late. Under a layer drawn
  /// through an offscreen buffer, such as [Opacity] below 1, the cleared area
  /// shows what that layer covers, not the image.
  final String? nativeBackground;

  /// The sections, one to five.
  final List<WinPhonePanoramaSection> sections;

  /// The section shown first.
  final int initialIndex;

  /// Called with the index of the section that settles in view.
  final ValueChanged<int>? onChanged;

  /// The most sections a panorama may have: five (docs/design-language.md
  /// section 5.2, S6, [verified: primary source]).
  static const int maxSections = 5;

  /// Width of a section: 432, the screen's width less 48 (Microsoft.Phone.dll,
  /// Panorama.AdjustedViewportWidth, [verified: primary source]).
  static const double sectionWidth = 432;

  /// Title size: 170 (S37, generic.xaml:131, [verified: primary source]).
  static const double titleFontSize = 170;

  /// Title letter spacing: the character spacing of -35 (S37,
  /// generic.xaml:131), read as thousandths of the font size [inference].
  static const double titleLetterSpacing = -35 / 1000 * titleFontSize;

  /// Title margin: 10, -34, 0, 0 (S37, generic.xaml:129, [verified: primary
  /// source]).
  static const EdgeInsets titleMargin = EdgeInsets.fromLTRB(10, -34, 0, 0);

  /// Left margin of a section: 12 (S37, generic.xaml:150, [verified: primary
  /// source]).
  static const double sectionMargin = 12;

  /// Section title size: 66 px, 50 pt (S37, generic.xaml:156, and S31,
  /// [verified: primary source]).
  static const double headerFontSize = 66;

  /// Section title letter spacing: the character spacing of -35 (S37,
  /// generic.xaml:156, and S31), read as thousandths of the font size
  /// [inference].
  static const double headerLetterSpacing = -35 / 1000 * headerFontSize;

  /// Section title margin, inside the section's own margin: 12, -2, 0, 38
  /// (S37, generic.xaml:155, [verified: primary source]).
  static const EdgeInsets headerMargin = EdgeInsets.fromLTRB(12, -2, 0, 38);

  /// The speed of a slow layer as a share of the sections' speed: the layer's
  /// width less 0.8 of the screen, over the width of all the sections, with
  /// the screen's width as the floor for both widths. Over one lap of the
  /// sections the layer moves its own width less 0.8 of a screen. The WP8
  /// Panorama computes it this way in the PanRate getters of
  /// PanningBackgroundLayer and PanningTitleLayer (Microsoft.Phone.dll, read as
  /// IL, [verified: primary source]). A 1024 px image behind five sections
  /// moves at 0.30, a 480 px one at 0.04.
  static double layerRate(double layerWidth, double screenWidth, double sectionsWidth) {
    return (math.max(screenWidth, layerWidth) - screenWidth * 0.8) / math.max(screenWidth, sectionsWidth);
  }

  /// What the title layer adds to the title's width before [layerRate]: 0.625
  /// of the screen's width (Microsoft.Phone.dll,
  /// PanningTitleLayer.WidthAdjustment, [verified: primary source]).
  static const double titleWidthAdjustment = 0.625;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final TextStyle titleStyle = theme.textTheme.huge.copyWith(
      fontSize: titleFontSize,
      letterSpacing: titleLetterSpacing,
    );
    return _ParallaxCanvas(
      title: title,
      titleStyle: titleStyle,
      titleOffset: Offset(titleMargin.left, titleMargin.top),
      sectionsTop: _titleRowHeight(context, title, titleStyle, titleMargin.top),
      background: background,
      backgroundWidth: backgroundWidth,
      nativeBackground: nativeBackground,
      sections: sections,
      sectionWidth: sectionWidth,
      headerStyle: theme.textTheme.title1.copyWith(fontSize: headerFontSize, letterSpacing: headerLetterSpacing),
      headerMargin: headerMargin.copyWith(left: sectionMargin + headerMargin.left),
      sectionPadding: const EdgeInsets.only(left: sectionMargin),
      minWrapCount: 2,
      snaps: true,
      initialIndex: initialIndex,
      onChanged: onChanged,
    );
  }
}

/// A Windows Phone 8.1 hub, the panorama's successor: a header over sections
/// that pan sideways over a background.
///
/// The metrics are the WP8.1 Hub template's (docs/design-language.md section
/// 2.4, S33 and S34, [verified: primary source]): header Light 78 with
/// character spacing -22 and margin 15, 1, 0, 0; section titles Semibold 19
/// with character spacing -10 and margin -1, 5, 0, 31.5; sections with a
/// 19 px left margin. Those are WinRT view pixels, so each is multiplied by
/// [WinPhoneScale.winRtToWp8] (S45): header 97.5, section titles 23.75,
/// section margin 23.75.
///
/// It differs from [WinPhonePanorama] in more than size. The S34 Hub and
/// HubSection templates (read 2026-12-11) give the background and the header
/// parallax transforms and section titles none, set the scroll viewer's snap
/// points to None, and name a WrappingTransform on each section and a
/// WrapBackground [verified: primary source]. From those names this hub moves
/// section titles with their section and stops a pan where the finger leaves
/// it [inference].
///
/// A hub of two sections does not wrap, and its sections are 90% of the
/// window wide, 432 of 480 (Windows developer blog, "Tips and tricks for using
/// XAML controls in your universal Windows apps", 2014-07-22, [verified:
/// primary source]). With three or more sections it wraps from the last to the
/// first; WinUI's Hub code has a wrapping mode, so this is [inference]. The
/// same post says the phone hub looks and feels like the WP8 panorama, so the
/// background and header move at [WinPhonePanorama.layerRate] [inference].
class WinPhoneHub extends StatelessWidget {
  /// Creates a hub.
  const WinPhoneHub({
    super.key,
    this.header,
    this.background,
    this.backgroundWidth,
    this.nativeBackground,
    required this.sections,
    this.initialIndex = 0,
    this.onChanged,
  }) : assert(sections.length > 0),
       assert(initialIndex >= 0 && initialIndex < sections.length);

  /// The header across the top, shown as given.
  final String? header;

  /// The image or decoration behind everything, laid out [backgroundWidth]
  /// wide and as tall as the hub.
  final Widget? background;

  /// How wide the background is laid out, in WP8 pixels, as
  /// [WinPhonePanorama.backgroundWidth] describes.
  final double? backgroundWidth;

  /// An asset image that the Windows Phone runner draws and moves under the
  /// frame, as [WinPhonePanorama.nativeBackground] describes.
  final String? nativeBackground;

  /// The sections.
  final List<WinPhonePanoramaSection> sections;

  /// The section shown first.
  final int initialIndex;

  /// Called with the index of the section nearest the left edge after it
  /// changes.
  final ValueChanged<int>? onChanged;

  /// Header size: 78 WinRT pixels (S33, [verified: primary source]) times
  /// 1.25 (S45), so 97.5.
  static const double headerFontSize = 78 * WinPhoneScale.winRtToWp8;

  /// Header letter spacing: character spacing -22 in thousandths of the size
  /// (S33; the reading is [inference]).
  static const double headerLetterSpacing = -22 / 1000 * headerFontSize;

  /// Header margin: 15, 1, 0, 0 WinRT pixels (S33, [verified: primary
  /// source]) times 1.25 (S45).
  static const EdgeInsets headerMargin = EdgeInsets.fromLTRB(
    15 * WinPhoneScale.winRtToWp8,
    1 * WinPhoneScale.winRtToWp8,
    0,
    0,
  );

  /// Section title size: 19 WinRT pixels (S33, [verified: primary source])
  /// times 1.25 (S45), so 23.75.
  static const double sectionHeaderFontSize = 19 * WinPhoneScale.winRtToWp8;

  /// Section title letter spacing: character spacing -10 in thousandths of
  /// the size (S33; the reading is [inference]).
  static const double sectionHeaderLetterSpacing = -10 / 1000 * sectionHeaderFontSize;

  /// Section title margin: -1, 5, 0, 31.5 WinRT pixels (S33, [verified:
  /// primary source]) times 1.25 (S45).
  static const EdgeInsets sectionHeaderMargin = EdgeInsets.fromLTRB(
    -1 * WinPhoneScale.winRtToWp8,
    5 * WinPhoneScale.winRtToWp8,
    0,
    31.5 * WinPhoneScale.winRtToWp8,
  );

  /// Section margin: 19, 0, 0, 0 WinRT pixels (S33, [verified: primary
  /// source]) times 1.25 (S45).
  static const EdgeInsets sectionMargin = EdgeInsets.only(left: 19 * WinPhoneScale.winRtToWp8);

  /// Width of a section: 90% of the window, 432 (the 2014-07-22 blog post,
  /// [verified: primary source]).
  static const double sectionWidth = WinPhonePanorama.sectionWidth;

  /// The fewest sections that wrap: three, since two do not (the 2014-07-22
  /// blog post, [verified: primary source]).
  static const int minWrapCount = 3;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final TextStyle headerStyle = theme.textTheme.huge.copyWith(
      fontSize: headerFontSize,
      letterSpacing: headerLetterSpacing,
    );
    return _ParallaxCanvas(
      title: header,
      titleStyle: headerStyle,
      titleOffset: Offset(headerMargin.left, headerMargin.top),
      sectionsTop: _titleRowHeight(context, header, headerStyle, headerMargin.top),
      background: background,
      backgroundWidth: backgroundWidth,
      nativeBackground: nativeBackground,
      sections: sections,
      sectionWidth: sectionWidth,
      headerStyle: theme.textTheme.normal.copyWith(
        fontSize: sectionHeaderFontSize,
        fontWeight: WinPhoneFontWeight.semibold,
        letterSpacing: sectionHeaderLetterSpacing,
      ),
      headerMargin: sectionHeaderMargin.copyWith(left: sectionMargin.left + sectionHeaderMargin.left),
      sectionPadding: sectionMargin,
      minWrapCount: minWrapCount,
      snaps: false,
      initialIndex: initialIndex,
      onChanged: onChanged,
    );
  }
}

// Height of the row the title sits in: its line box plus its top margin, as a XAML Auto row measures it.
double _titleRowHeight(BuildContext context, String? title, TextStyle style, double top) {
  if (title == null) {
    return 0;
  }
  final TextPainter painter = TextPainter(
    text: TextSpan(text: title, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout();
  final double height = painter.height;
  painter.dispose();
  return height + top < 0 ? 0 : height + top;
}

class _ParallaxCanvas extends StatefulWidget {
  const _ParallaxCanvas({
    required this.title,
    required this.titleStyle,
    required this.titleOffset,
    required this.sectionsTop,
    required this.background,
    required this.backgroundWidth,
    required this.nativeBackground,
    required this.sections,
    required this.sectionWidth,
    required this.headerStyle,
    required this.headerMargin,
    required this.sectionPadding,
    required this.minWrapCount,
    required this.snaps,
    required this.initialIndex,
    required this.onChanged,
  });

  final String? title;
  final TextStyle titleStyle;
  final Offset titleOffset;
  final double sectionsTop;
  final Widget? background;
  final double? backgroundWidth;
  final String? nativeBackground;
  final List<WinPhonePanoramaSection> sections;
  final double sectionWidth;
  final TextStyle headerStyle;
  final EdgeInsets headerMargin;
  final EdgeInsets sectionPadding;
  final int minWrapCount;
  final bool snaps;
  final int initialIndex;
  final ValueChanged<int>? onChanged;

  @override
  State<_ParallaxCanvas> createState() => _ParallaxCanvasState();
}

class _ParallaxCanvasState extends State<_ParallaxCanvas> {
  // Sections are virtual indexes counted from far enough in that a pan right never reaches section 0.
  static const int _laps = 1000;

  PageController? _controller;
  late int _selected = widget.initialIndex;

  // Repeats the controller's notifications for the layers that move with it. A controller made in build,
  // when the screen size changes, notifies while its page view takes it, so those come a frame late.
  final _Relay _scrolled = _Relay();
  bool _relayPending = false;

  void _relay() {
    if (SchedulerBinding.instance.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      _scrolled.relay();
    } else if (!_relayPending) {
      _relayPending = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _relayPending = false;
        if (mounted) {
          _scrolled.relay();
        }
      });
    }
  }

  // The native background: the image's size once the runner has loaded it for this canvas, whether the
  // route is at rest (neither turning nor under another page), the canvas-to-view transform taken at rest,
  // and the latest pan, box width and rect sent.
  Size? _imageSize;
  bool _settled = true;
  ModalRoute<Object?>? _route;
  Matrix4? _toView;
  Size? _measuredSize;
  bool _measuring = false;
  bool _following = false;
  double _pan = 0;
  double _boxWidth = 0;
  Rect? _placed;

  @override
  void initState() {
    super.initState();
    WinPhoneNativeBackground.owner.addListener(_ownerChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ModalRoute<Object?>? route = ModalRoute.of(context);
    if (route != _route) {
      _route?.animation?.removeStatusListener(_routeMoved);
      _route?.secondaryAnimation?.removeStatusListener(_routeMoved);
      _route = route;
      route?.animation?.addStatusListener(_routeMoved);
      route?.secondaryAnimation?.addStatusListener(_routeMoved);
      _settled = _routeSettled();
      _toView = null;
      if (WinPhoneNativeBackground.owner.value != this) {
        // Loading starts while the page turns in, so the image is ready when it stops.
        _show();
      }
    }
  }

  bool _routeSettled() {
    final ModalRoute<Object?>? route = _route;
    return route == null || ((route.animation?.isCompleted ?? true) && (route.secondaryAnimation?.isDismissed ?? true));
  }

  void _routeMoved(AnimationStatus status) {
    final bool settled = _routeSettled();
    if (settled == _settled) {
      return;
    }
    setState(() {
      _settled = settled;
      _toView = null;
    });
    if (settled && WinPhoneNativeBackground.owner.value != this) {
      _show();
    }
  }

  void _ownerChanged() {
    // Owners change in other widgets' build and dispose, where this one cannot rebuild.
    scheduleMicrotask(() {
      if (!mounted) {
        return;
      }
      final Object? owner = WinPhoneNativeBackground.owner.value;
      if (owner == null && _settled) {
        _show();
      } else if (owner != this && _imageSize != null) {
        setState(() => _imageSize = null);
      }
    });
  }

  void _show() {
    final String? asset = widget.nativeBackground;
    if (asset == null) {
      return;
    }
    _imageSize = null;
    _placed = null;
    WinPhoneNativeBackground.show(this, asset).then((Size? size) {
      if (mounted) {
        setState(() {
          _imageSize = size;
          _toView = null;
        });
      }
    });
  }

  bool get _owns => _imageSize != null && WinPhoneNativeBackground.owner.value == this;

  // The transform is taken after a frame drawn at rest, and the image placed, before the canvas clears.
  void _measure(Duration _) {
    _measuring = false;
    final RenderObject? box = mounted ? context.findRenderObject() : null;
    if (!_settled || !_owns || box is! RenderBox || !box.hasSize) {
      return;
    }
    setState(() {
      _toView = box.getTransformTo(null);
      _measuredSize = box.size;
    });
    _place();
  }

  // The page can move the canvas without rebuilding it, as WinPhonePage's scroll does for the keyboard,
  // so while the area is clear the transform is checked after every frame that is drawn anyway.
  void _follow(Duration _) {
    _following = false;
    final RenderObject? box = mounted ? context.findRenderObject() : null;
    if (_toView == null || !_settled || !_owns || box is! RenderBox || !box.attached || box.size != _measuredSize) {
      return;
    }
    final Matrix4 toView = box.getTransformTo(null);
    if (toView != _toView) {
      _toView = toView;
      _place();
    }
    _following = true;
    WidgetsBinding.instance.addPostFrameCallback(_follow);
  }

  void _place() {
    final Matrix4? toView = _toView;
    final Size? image = _imageSize;
    final Size? canvas = _measuredSize;
    if (toView == null || image == null || canvas == null) {
      return;
    }
    final Rect box = Rect.fromLTWH(-_pan, 0, _boxWidth, canvas.height);
    final Rect rect = MatrixUtils.transformRect(toView, winPhoneCoverRect(image, box));
    if (rect != _placed) {
      _placed = rect;
      WinPhoneNativeBackground.place(this, rect);
    }
  }

  int get _count => widget.sections.length;

  bool get _wraps => _count >= widget.minWrapCount;

  int _virtual(int index) => _wraps ? _count * _laps + index : index;

  @override
  void didUpdateWidget(_ParallaxCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sections.length != _count) {
      _selected = _selected.clamp(0, _count - 1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final PageController? controller = _controller;
        if (mounted && controller != null && controller.hasClients) {
          controller.jumpToPage(_virtual(_selected));
        }
      });
    }
    if (oldWidget.nativeBackground != widget.nativeBackground) {
      if (widget.nativeBackground == null) {
        WinPhoneNativeBackground.hide(this);
        _imageSize = null;
      } else {
        _show();
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _scrolled.dispose();
    _route?.animation?.removeStatusListener(_routeMoved);
    _route?.secondaryAnimation?.removeStatusListener(_routeMoved);
    WinPhoneNativeBackground.owner.removeListener(_ownerChanged);
    WinPhoneNativeBackground.hide(this);
    super.dispose();
  }

  // The section's share of the viewport is known only at layout, so a new width needs a new controller.
  PageController _controllerFor(double fraction) {
    final PageController? current = _controller;
    if (current != null && (current.viewportFraction - fraction).abs() < 1e-9) {
      return current;
    }
    final PageController next = PageController(viewportFraction: fraction, initialPage: _virtual(_selected));
    _controller = next;
    next.addListener(_relay);
    if (current != null) {
      current.removeListener(_relay);
      WidgetsBinding.instance.addPostFrameCallback((_) => current.dispose());
    }
    return next;
  }

  double _pageOf(PageController controller) {
    if (controller.hasClients && controller.position.haveDimensions) {
      return controller.page ?? _virtual(_selected).toDouble();
    }
    return _virtual(_selected).toDouble();
  }

  // Distance in sections that the slow layers have travelled: forward through the cycle, then back to the
  // start over the turn from the last section to the first.
  double _travel(double page) {
    if (!_wraps) {
      return page.clamp(0, _count - 1).toDouble();
    }
    final double r = page % _count;
    final int last = _count - 1;
    return r <= last ? r : last * (_count - r);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth;
        final double fraction = width > widget.sectionWidth ? widget.sectionWidth / width : 1;
        final PageController controller = _controllerFor(fraction);
        final double section = width * fraction;
        final double sectionsWidth = section * _count;
        final Size? image = _owns ? _imageSize : null;
        final double layerWidth = widget.backgroundWidth ?? image?.width ?? math.max(sectionsWidth, width);
        final double backgroundRate = WinPhonePanorama.layerRate(layerWidth, width, sectionsWidth);
        final double backgroundTravel = backgroundRate * section * (_count - 1);
        final double titleRate = WinPhonePanorama.layerRate(
          _titleWidth(context) + width * WinPhonePanorama.titleWidthAdjustment,
          width,
          sectionsWidth,
        );
        return ClipRect(
          child: Stack(
            children: <Widget>[
              if (widget.background != null || _owns)
                AnimatedBuilder(
                  animation: _scrolled,
                  child: widget.background,
                  builder: (BuildContext context, Widget? child) {
                    _pan = backgroundRate * section * _travel(_pageOf(controller));
                    _boxWidth = math.max(layerWidth, width + backgroundTravel);
                    if (_settled && _owns) {
                      if (_toView != null && _measuredSize == Size(width, constraints.maxHeight)) {
                        _place();
                        if (!_following) {
                          _following = true;
                          WidgetsBinding.instance.addPostFrameCallback(_follow);
                        }
                        return const Positioned.fill(child: WinPhoneClearBox());
                      }
                      if (!_measuring) {
                        _measuring = true;
                        WidgetsBinding.instance.addPostFrameCallback(_measure);
                      }
                    }
                    return Positioned(
                      left: -_pan,
                      top: 0,
                      bottom: 0,
                      width: _boxWidth,
                      child: child ?? const SizedBox(),
                    );
                  },
                ),
              if (widget.title != null)
                AnimatedBuilder(
                  animation: _scrolled,
                  builder: (BuildContext context, Widget? child) {
                    return Positioned(
                      left: widget.titleOffset.dx - titleRate * section * _travel(_pageOf(controller)),
                      top: widget.titleOffset.dy,
                      child: child!,
                    );
                  },
                  child: Text(widget.title!, style: widget.titleStyle, maxLines: 1, softWrap: false),
                ),
              Positioned.fill(
                child: PageView.builder(
                  controller: controller,
                  padEnds: false,
                  pageSnapping: widget.snaps,
                  itemCount: _wraps ? null : _count,
                  onPageChanged: (int page) {
                    _selected = page % _count;
                    widget.onChanged?.call(_selected);
                  },
                  itemBuilder: (BuildContext context, int page) {
                    return _buildSection(page);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  double _titleWidth(BuildContext context) {
    final String? title = widget.title;
    if (title == null) {
      return 0;
    }
    final TextPainter painter = TextPainter(
      text: TextSpan(text: title, style: widget.titleStyle),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final double width = painter.width;
    painter.dispose();
    return width;
  }

  Widget _buildSection(int page) {
    final WinPhonePanoramaSection data = widget.sections[page % _count];
    return Padding(
      padding: EdgeInsets.only(top: widget.sectionsTop),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (data.header != null)
            XamlMargin(
              margin: widget.headerMargin,
              child: Text(data.header!, style: widget.headerStyle, maxLines: 1, softWrap: false),
            ),
          Expanded(
            child: Padding(padding: widget.sectionPadding, child: data.child),
          ),
        ],
      ),
    );
  }
}

class _Relay extends ChangeNotifier {
  void relay() => notifyListeners();
}
