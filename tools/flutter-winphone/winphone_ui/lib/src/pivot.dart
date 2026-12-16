import 'package:flutter/widgets.dart';

import 'margin.dart';
import 'theme.dart';

/// One page of a [WinPhonePivot].
@immutable
class WinPhonePivotItem {
  /// Creates a pivot page with a header of one or two words.
  const WinPhonePivotItem({required this.header, required this.child});

  /// The header text. It is shown lowercased.
  final String header;

  /// The page content.
  final Widget child;
}

/// A Windows Phone pivot: a row of large lowercase headers over pages that
/// swipe sideways.
///
/// The header row moves with the pages: as a page slides, its header slides
/// out to the left and the next header moves into its place. The selected
/// header is at full opacity, the others at the theme's
/// [WinPhoneThemeData.pivotUnselectedOpacity] (0.4 dark, 0.23144 light), and
/// the next header peeks in at the right. Tapping a header goes to its page.
/// Headers are Semilight 72 and the application title above them is
/// Semibold 22.667, uppercased; pages have a 12, 28, 12, 0 margin (WP8 theme
/// files, docs/design-language.md section 2.4, S31, [verified: primary
/// source]). The title has the margin 24, 17, 0, -7, and each header the
/// padding 21, 0, 1, 0, so the first header starts 21 px from the left and
/// headers are 22 px apart (the Pivot and PivotHeaderItem templates in
/// Microsoft.Phone.dll, S37, generic.xaml:192 and 279, [verified: primary
/// source]).
///
/// Microsoft's rules (S5): at most four pages, one or two words per header,
/// and no pivot, slider, toggle switch, map or text box inside a page.
///
/// Like the phone's pivot, it wraps: a swipe left on the last page goes to the
/// first and a swipe right on the first goes to the last
/// (docs/design-language.md section 5.1, S5, [verified: primary source]). The
/// headers always run from the selected one to the right in page order, so the
/// header of the page before rests at the end of the row and slides in from the
/// left on a swipe right. A tap on a header moves forward to it [inference].
///
/// When the headers are short enough that the whole row fits on screen, the
/// header that wraps would vanish at one end of the row and appear at the
/// other. While a header is partly past the left edge, a copy of it is drawn
/// one row length to the right, faded by the share that is past the edge, so
/// it slides out at one end as it slides in at the other [inference].
class WinPhonePivot extends StatefulWidget {
  /// Creates a pivot.
  const WinPhonePivot({super.key, this.title, required this.items, this.initialIndex = 0, this.onChanged})
    : assert(items.length > 0),
      assert(initialIndex >= 0 && initialIndex < items.length);

  /// The application title above the headers, shown uppercased.
  final String? title;

  /// The pages, ideally no more than four.
  final List<WinPhonePivotItem> items;

  /// The page shown first.
  final int initialIndex;

  /// Called with the index of the page that settles in view.
  final ValueChanged<int>? onChanged;

  /// Left edge of the title: 24 (S37, generic.xaml:279, [verified: primary
  /// source]).
  static const double titleInset = 24;

  /// Left edge of the selected header: the 21 left padding of a header
  /// (S37, generic.xaml:192, [verified: primary source]).
  static const double inset = 21;

  /// Space between two headers: one header's 1 right padding plus the next
  /// one's 21 left padding (S37, generic.xaml:192, [verified: primary
  /// source]).
  static const double headerGap = 22;

  @override
  State<WinPhonePivot> createState() => _WinPhonePivotState();
}

class _WinPhonePivotState extends State<WinPhonePivot> {
  // Pages are virtual indexes counted from far enough in that a swipe right never reaches page 0.
  static const int _laps = 1000;

  late final PageController _controller = PageController(initialPage: _virtual(widget.initialIndex));
  late int _selected = widget.initialIndex;

  int get _count => widget.items.length;

  bool get _wraps => _count > 1;

  int _virtual(int index) => _wraps ? _count * _laps + index : index;

  @override
  void didUpdateWidget(WinPhonePivot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.items.length != _count) {
      _selected = _selected.clamp(0, _count - 1);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _controller.hasClients) {
          _controller.jumpToPage(_virtual(_selected));
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double get _page {
    if (_controller.hasClients && _controller.position.haveDimensions) {
      return _controller.page ?? _virtual(_selected).toDouble();
    }
    return _virtual(_selected).toDouble();
  }

  void _goTo(int index) {
    final int current = _page.round();
    final int forward = (index - current) % _count;
    if (forward == 0) {
      return;
    }
    _controller.animateToPage(
      current + forward,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final TextDirection direction = Directionality.of(context);
    final List<String> headers = <String>[for (final WinPhonePivotItem item in widget.items) item.header.toLowerCase()];
    final List<double> starts = <double>[];
    final List<double> widths = <double>[];
    final TextStyle copyStyle = DefaultTextStyle.of(context).style.merge(theme.textTheme.pivotHeader);
    double x = 0;
    double stripHeight = 0;
    for (final String header in headers) {
      final TextPainter painter = TextPainter(
        text: TextSpan(text: header, style: theme.textTheme.pivotHeader),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      starts.add(x);
      widths.add(painter.width);
      x += painter.width + WinPhonePivot.headerGap;
      if (painter.height > stripHeight) {
        stripHeight = painter.height;
      }
      painter.dispose();
    }
    final double lap = x;

    double startOf(int page) => starts[page % _count] + (page ~/ _count) * lap;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.title != null)
          XamlMargin(
            margin: const EdgeInsets.fromLTRB(WinPhonePivot.titleInset, 17, 0, -7),
            child: Text(widget.title!.toUpperCase(), style: theme.textTheme.pivotTitle, maxLines: 1),
          ),
        SizedBox(
          height: stripHeight,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (BuildContext context, Widget? _) {
                final double page = _wraps ? _page : 0;
                final int lower = page.floor();
                final double t = page - lower;
                final double offset = startOf(lower) + (startOf(lower + 1) - startOf(lower)) * t;
                final double rowStart = startOf(lower) - offset;
                final List<Widget> children = <Widget>[];
                for (int i = 0; i < headers.length; i++) {
                  final double x = _placeInRow(starts[i] - offset, rowStart, lap);
                  final double opacity = _headerOpacity(i, page, _count, theme.pivotUnselectedOpacity);
                  children.add(
                    Positioned(
                      left: WinPhonePivot.inset + x,
                      top: 0,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _goTo(i),
                        child: Opacity(
                          opacity: opacity,
                          child: Text(headers[i], style: theme.textTheme.pivotHeader, maxLines: 1, softWrap: false),
                        ),
                      ),
                    ),
                  );
                  final double width = widths[i] + WinPhonePivot.headerGap;
                  if (_wraps && x < 0 && width > 0) {
                    children.add(
                      Positioned(
                        key: ValueKey<String>('winphone-pivot-copy-$i'),
                        left: WinPhonePivot.inset + x + lap,
                        top: 0,
                        child: IgnorePointer(
                          child: ExcludeSemantics(
                            child: Opacity(
                              opacity: opacity * (-x / width).clamp(0.0, 1.0),
                              child: RichText(
                                text: TextSpan(text: headers[i], style: copyStyle),
                                textDirection: direction,
                                textScaler: scaler,
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }
                }
                return Stack(clipBehavior: Clip.none, children: children);
              },
            ),
          ),
        ),
        Expanded(
          child: PageView.builder(
            controller: _controller,
            itemCount: _wraps ? null : 1,
            onPageChanged: (int page) {
              _selected = page % _count;
              widget.onChanged?.call(_selected);
            },
            itemBuilder: (BuildContext context, int page) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 28, 12, 0),
                child: widget.items[page % _count].child,
              );
            },
          ),
        ),
      ],
    );
  }

  // Moves a header by whole laps of the row so it lands in [rowStart, rowStart + lap).
  static double _placeInRow(double x, double rowStart, double lap) {
    if (lap <= 0) {
      return x;
    }
    return x + ((rowStart - x) / lap - 1e-6).ceil() * lap;
  }

  static double _headerOpacity(int index, double page, int count, double dimmed) {
    final double ahead = (page - index) % count;
    final double distance = ahead < count - ahead ? ahead : count - ahead;
    final double closeness = (1 - distance).clamp(0.0, 1.0);
    return dimmed + (1 - dimmed) * closeness;
  }
}
