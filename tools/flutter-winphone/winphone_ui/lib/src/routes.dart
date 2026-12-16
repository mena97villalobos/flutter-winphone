import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'motion.dart';
import 'theme.dart';

/// A page route with the Windows Phone turnstile transition.
///
/// Pages turn about their left edge like a door, with the Windows Phone
/// Toolkit's storyboards (S41, Transitions/Storyboards/Turnstile*.xaml,
/// [verified: primary source]). Going forward, the old page turns out from
/// 0 to 50 degrees over [WinPhoneMotion.turnstileOutDuration] with an
/// exponential ease in, staying opaque until its last 10 ms; then the new
/// page appears and turns in from -80 to 0 degrees over
/// [WinPhoneMotion.turnstileInDuration] with an exponential ease out. Going
/// back, the top page turns out from 0 to -80 degrees and the page below
/// turns in from 50 to 0, with the same times and eases. The in phase
/// starts when the out phase ends, as the Toolkit's frame does it (S41,
/// TransitionFrame.cs:196 and 265-292).
///
/// The old page turns out only when it is a turnstile route too; any other
/// page stays still while the new one turns in over it. Wrap items of a page
/// in [WinPhoneFeather] to turn them one after another.
class WinPhoneTurnstilePageRoute<T> extends PageRouteBuilder<T> {
  /// Creates a turnstile route around [builder].
  WinPhoneTurnstilePageRoute({required WidgetBuilder builder, super.settings, super.fullscreenDialog})
    : super(
        pageBuilder: (BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
            builder(context),
        transitionDuration: WinPhoneMotion.turnstileDuration,
        reverseTransitionDuration: WinPhoneMotion.turnstileDuration,
        transitionsBuilder: winPhoneTurnstileTransition,
      );

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) => nextRoute is WinPhoneTurnstilePageRoute;
}

/// Builds the turnstile transition for [child]; usable as the
/// `transitionsBuilder` of any [PageRouteBuilder].
Widget winPhoneTurnstileTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  return AnimatedBuilder(
    animation: Listenable.merge(<Listenable>[animation, secondaryAnimation]),
    child: _FeatherHost(animation: animation, secondaryAnimation: secondaryAnimation, child: child),
    builder: (BuildContext context, Widget? child) {
      final double angle = _upperAngle(animation, 0) + _lowerAngle(secondaryAnimation, 0);
      return Opacity(
        opacity: _opacity(animation, secondaryAnimation),
        child: Transform(
          alignment: Alignment.centerLeft,
          transform: angle == 0
              ? Matrix4.identity()
              : (Matrix4.identity()
                  ..setEntry(3, 2, WinPhoneMotion.perspective)
                  ..rotateY(angle)),
          child: child,
        ),
      );
    },
  );
}

double _ms(Duration duration) => duration.inMicroseconds / 1000;

final double _outMs = _ms(WinPhoneMotion.turnstileOutDuration);
final double _inMs = _ms(WinPhoneMotion.turnstileInDuration);
final double _totalMs = _ms(WinPhoneMotion.turnstileDuration);
final double _holdMs = _ms(WinPhoneMotion.turnstileOutOpacityHold);
final double _fadeMs = _ms(WinPhoneMotion.turnstileInFade);

// A route's animation drives the upper page, which turns in going forward and out going back; its
// secondary animation drives the lower page, which does the opposite. Curves are applied by hand: the
// transition runs on every frame, and a CurvedAnimation made there would leave a listener behind.

bool _back(Animation<double> animation) => animation.status == AnimationStatus.reverse;

double _elapsed(Animation<double> animation) => (_back(animation) ? 1 - animation.value : animation.value) * _totalMs;

double _upperTime(Animation<double> animation) {
  final double ms = _elapsed(animation);
  return _back(animation) ? (ms / _outMs).clamp(0.0, 1.0) : ((ms - _outMs) / _inMs).clamp(0.0, 1.0);
}

double _lowerTime(Animation<double> secondaryAnimation) {
  final double ms = _elapsed(secondaryAnimation);
  return _back(secondaryAnimation) ? ((ms - _outMs) / _inMs).clamp(0.0, 1.0) : (ms / _outMs).clamp(0.0, 1.0);
}

double _upperPhaseMs(Animation<double> animation) => _back(animation) ? _outMs : _inMs;

double _lowerPhaseMs(Animation<double> secondaryAnimation) => _back(secondaryAnimation) ? _inMs : _outMs;

double _delayed(double time, double delay) => delay <= 0 ? time : ((time - delay) / (1 - delay)).clamp(0.0, 1.0);

double _upperAngle(Animation<double> animation, double delay) {
  final double time = _delayed(_upperTime(animation), delay);
  return _back(animation)
      ? -WinPhoneMotion.turnstileInAngle * WinPhoneMotion.turnstileOutCurve.transform(time)
      : -WinPhoneMotion.turnstileInAngle * (1 - WinPhoneMotion.turnstileInCurve.transform(time));
}

double _lowerAngle(Animation<double> secondaryAnimation, double delay) {
  final double time = _delayed(_lowerTime(secondaryAnimation), delay);
  return _back(secondaryAnimation)
      ? WinPhoneMotion.turnstileOutAngle * (1 - WinPhoneMotion.turnstileInCurve.transform(time))
      : WinPhoneMotion.turnstileOutAngle * WinPhoneMotion.turnstileOutCurve.transform(time);
}

double _fadeIn(double ms) => ((ms - _outMs) / _fadeMs).clamp(0.0, 1.0);

double _fadeOut(double ms) => 1 - ((ms - _holdMs) / (_outMs - _holdMs)).clamp(0.0, 1.0);

double _opacity(Animation<double> animation, Animation<double> secondaryAnimation) {
  final double upper = _back(animation) ? _fadeOut(_elapsed(animation)) : _fadeIn(_elapsed(animation));
  final double lower = _back(secondaryAnimation)
      ? _fadeIn(_elapsed(secondaryAnimation))
      : _fadeOut(_elapsed(secondaryAnimation));
  return upper * lower;
}

/// Marks [child] as a feathered item of a turnstile page.
///
/// During the turnstile transition, feathered items turn one after another
/// from the top of the page down, as the Windows Phone Toolkit's
/// TurnstileFeatherEffect does (S41, TurnstileFeatherEffect.cs:30-114,
/// [verified: primary source]). Each item starts
/// [WinPhoneMotion.turnstileFeatherInDelay] (40 ms) after the one before it
/// on the upper page, which turns in going forward and out going back, and
/// [WinPhoneMotion.turnstileFeatherOutDelay] (50 ms) after it on the lower
/// page. Each item turns about an axis a fifth of its own width to its left
/// ([WinPhoneMotion.turnstileFeatherCenterOfRotationX]), with the angles and
/// eases of the page turn. An item waiting to turn in stays hidden.
///
/// Two things differ from the Toolkit, both [inference]. In the Toolkit each
/// item takes the full 350 or 250 ms and the feathered transition grows with
/// the number of items; a Flutter route has a fixed duration, so here every
/// item lands with the page and later items turn faster (see
/// [WinPhoneMotion.turnstileFeatherSpread]). And in the Toolkit a feathered
/// page does not turn as a whole; here the parts outside any
/// [WinPhoneFeather] keep the page turn, so a page with no feathered items
/// still moves.
///
/// Items with an [index] go first, in index order; the rest follow in their
/// order on screen, top to bottom, then left to right. Items outside the
/// page, or scrolled out of their list's view, do not count. Outside a
/// turnstile route, and inside another [WinPhoneFeather], this widget does
/// nothing.
///
/// Each item draws with one extra transform and an opacity of exactly 0 or
/// 1, so it adds no offscreen layer.
class WinPhoneFeather extends StatefulWidget {
  /// Marks [child] for feathering, at [index] if given.
  const WinPhoneFeather({super.key, this.index, required this.child}) : assert(index == null || index >= 0);

  /// The item's place in the sequence, or null to use its place on screen.
  final int? index;

  /// The item.
  final Widget child;

  @override
  State<WinPhoneFeather> createState() => _WinPhoneFeatherState();
}

class _WinPhoneFeatherState extends State<WinPhoneFeather> {
  _FeatherHostState? _host;
  ScrollableState? _scrollable;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrollable = Scrollable.maybeOf(context);
    final _FeatherHostState? host = _FeatherScope.maybeOf(context);
    if (host != _host) {
      _host?._remove(this);
      _host = host?.._add(this);
    }
  }

  @override
  void didUpdateWidget(WinPhoneFeather oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      _host?._order = null;
    }
  }

  @override
  void dispose() {
    _host?._remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _FeatherHostState? host = _host;
    if (host == null) {
      return widget.child;
    }
    return AnimatedBuilder(
      animation: _FeatherScope.listenableOf(context),
      child: _FeatherScope(host: null, listenable: null, child: widget.child),
      builder: (BuildContext _, Widget? child) {
        Matrix4? transform;
        bool hidden = false;
        if (host._turning) {
          final RenderObject? box = context.findRenderObject();
          final RenderBox? page = host._page;
          if (box is RenderBox && box.attached && box.hasSize && page != null) {
            final Animation<double> animation = host.widget.animation;
            final Animation<double> secondaryAnimation = host.widget.secondaryAnimation;
            final double upperDelay = host._delay(
              this,
              _upperPhaseMs(animation),
              WinPhoneMotion.turnstileFeatherInDelay,
            );
            final double lowerDelay = host._delay(
              this,
              _lowerPhaseMs(secondaryAnimation),
              WinPhoneMotion.turnstileFeatherOutDelay,
            );
            final double pageAngle = _upperAngle(animation, 0) + _lowerAngle(secondaryAnimation, 0);
            final double ownAngle = _upperAngle(animation, upperDelay) + _lowerAngle(secondaryAnimation, lowerDelay);
            final double left = box.localToGlobal(Offset.zero, ancestor: page).dx;
            final double axis = WinPhoneMotion.turnstileFeatherCenterOfRotationX * box.size.width;
            // The page's transform already holds the perspective and the page's angle about the page's
            // left edge; undo that angle, then turn by the item's own angle about its own axis.
            transform = Matrix4.translationValues(-left, 0, 0)
              ..rotateY(-pageAngle)
              ..translateByDouble(left + axis, 0, 0, 1)
              ..rotateY(ownAngle)
              ..translateByDouble(-axis, 0, 0, 1);
            if (!_back(animation)) {
              final double time = _upperTime(animation);
              hidden = hidden || (time > 0 && _delayed(time, upperDelay) == 0);
            }
            if (_back(secondaryAnimation)) {
              final double time = _lowerTime(secondaryAnimation);
              hidden = hidden || (time > 0 && _delayed(time, lowerDelay) == 0);
            }
          }
        }
        return Opacity(
          opacity: hidden ? 0 : 1,
          child: Transform(transform: transform ?? Matrix4.identity(), child: child),
        );
      },
    );
  }
}

class _FeatherHost extends StatefulWidget {
  const _FeatherHost({required this.animation, required this.secondaryAnimation, required this.child});

  final Animation<double> animation;
  final Animation<double> secondaryAnimation;
  final Widget child;

  @override
  State<_FeatherHost> createState() => _FeatherHostState();
}

class _FeatherHostState extends State<_FeatherHost> {
  final Set<_WinPhoneFeatherState> _items = <_WinPhoneFeatherState>{};
  late Listenable _listenable;
  Map<_WinPhoneFeatherState, int>? _order;
  int _lastStep = 0;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(_FeatherHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animation != oldWidget.animation || widget.secondaryAnimation != oldWidget.secondaryAnimation) {
      _unlisten(oldWidget);
      _listen();
    }
  }

  @override
  void dispose() {
    _unlisten(widget);
    super.dispose();
  }

  void _listen() {
    _listenable = Listenable.merge(<Listenable>[widget.animation, widget.secondaryAnimation]);
    widget.animation.addStatusListener(_statusChanged);
    widget.secondaryAnimation.addStatusListener(_statusChanged);
    _order = null;
  }

  void _unlisten(_FeatherHost old) {
    old.animation.removeStatusListener(_statusChanged);
    old.secondaryAnimation.removeStatusListener(_statusChanged);
  }

  void _statusChanged(AnimationStatus status) => _order = null;

  void _add(_WinPhoneFeatherState item) {
    _items.add(item);
    _order = null;
  }

  void _remove(_WinPhoneFeatherState item) {
    _items.remove(item);
    _order = null;
  }

  bool get _turning {
    final double upper = _upperTime(widget.animation);
    final double lower = _lowerTime(widget.secondaryAnimation);
    return (upper > 0 && upper < 1) || (lower > 0 && lower < 1);
  }

  RenderBox? get _page {
    final RenderObject? page = context.findRenderObject();
    return page is RenderBox && page.attached && page.hasSize ? page : null;
  }

  double _delay(_WinPhoneFeatherState item, double phaseMs, Duration stagger) {
    final int step = _steps()[item] ?? 0;
    if (step == 0) {
      return 0;
    }
    final double perStep = _ms(stagger) / phaseMs;
    return math.min(step * perStep, WinPhoneMotion.turnstileFeatherSpread * step / _lastStep);
  }

  // The order is read from the last layout once per transition; an entering
  // page is hidden for the out phase, so it has a layout by its turn.
  Map<_WinPhoneFeatherState, int> _steps() {
    final Map<_WinPhoneFeatherState, int>? cached = _order;
    if (cached != null) {
      return cached;
    }
    final RenderBox? page = _page;
    bool complete = page != null;
    final List<(_WinPhoneFeatherState, Offset)> placed = <(_WinPhoneFeatherState, Offset)>[];
    if (page != null) {
      for (final _WinPhoneFeatherState item in _items) {
        final RenderObject? box = item.context.findRenderObject();
        if (box is! RenderBox || !box.attached || !box.hasSize) {
          complete = false;
          continue;
        }
        final Offset at = box.localToGlobal(Offset.zero, ancestor: page);
        if ((at & box.size).overlaps(_visible(item, page))) {
          placed.add((item, at));
        }
      }
    }
    placed.sort(((_WinPhoneFeatherState, Offset) a, (_WinPhoneFeatherState, Offset) b) {
      final int? ai = a.$1.widget.index;
      final int? bi = b.$1.widget.index;
      if (ai != null && bi != null && ai != bi) {
        return ai.compareTo(bi);
      }
      if ((ai == null) != (bi == null)) {
        return ai == null ? 1 : -1;
      }
      final int byY = a.$2.dy.compareTo(b.$2.dy);
      return byY != 0 ? byY : a.$2.dx.compareTo(b.$2.dx);
    });
    final Map<_WinPhoneFeatherState, int> steps = <_WinPhoneFeatherState, int>{
      for (int i = 0; i < placed.length; i++) placed[i].$1: i,
    };
    _lastStep = math.max(placed.length - 1, 0);
    if (complete) {
      _order = steps;
    }
    return steps;
  }

  // A list lays out items beyond its edges, and those may still lie inside the
  // page, behind a title.
  Rect _visible(_WinPhoneFeatherState item, RenderBox page) {
    final Rect pageRect = Offset.zero & page.size;
    final RenderObject? view = item._scrollable?.context.findRenderObject();
    if (view is! RenderBox || !view.attached || !view.hasSize) {
      return pageRect;
    }
    return pageRect.intersect(view.localToGlobal(Offset.zero, ancestor: page) & view.size);
  }

  @override
  Widget build(BuildContext context) => _FeatherScope(host: this, listenable: _listenable, child: widget.child);
}

class _FeatherScope extends InheritedWidget {
  const _FeatherScope({required this.host, required this.listenable, required super.child});

  final _FeatherHostState? host;
  final Listenable? listenable;

  static _FeatherHostState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FeatherScope>()?.host;

  static Listenable listenableOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FeatherScope>()!.listenable!;

  @override
  bool updateShouldNotify(_FeatherScope oldWidget) => host != oldWidget.host || listenable != oldWidget.listenable;
}

/// A page route with the entrance page transition of WinUI's phone code:
/// the old page fades out, then the new page appears below its place and
/// slides up.
///
/// The numbers are EntranceNavigationTransitionInfo's (S42,
/// ThemeTransitions.cpp:3141-3227, [verified: primary source]; that this
/// code is the WP8.1 phone's is [inference]). Going forward, the old page
/// fades out over [WinPhoneMotion.entranceOutDuration] (150 ms); at 150 ms
/// the new page appears, with no fade, [WinPhoneMotion.entranceOffset]
/// below its place, and slides up over [WinPhoneMotion.entranceInDuration]
/// (300 ms). Going back, the top page drops by the same distance over
/// 150 ms and vanishes, then the page below fades in over 300 ms. Windows
/// 10 Mobile keeps the transition for "start over" moves (S24).
///
/// The old page belongs to another route, which this one cannot animate, so
/// the fade is drawn here as a cover in the theme's background color that
/// fades in over the old page, and out again going back. On a page in the
/// theme's background color that looks the same [inference].
class WinPhoneEntrancePageRoute<T> extends PageRouteBuilder<T> {
  /// Creates an entrance route around [builder].
  WinPhoneEntrancePageRoute({required WidgetBuilder builder, super.settings, super.fullscreenDialog})
    : super(
        pageBuilder: (BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation) =>
            builder(context),
        transitionDuration: WinPhoneMotion.entranceDuration,
        reverseTransitionDuration: WinPhoneMotion.entranceDuration,
        transitionsBuilder: winPhoneEntranceTransition,
      );

  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) => false;
}

/// Builds the entrance for [child]; usable as the `transitionsBuilder` of any
/// [PageRouteBuilder].
Widget winPhoneEntranceTransition(
  BuildContext context,
  Animation<double> animation,
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final double outMs = _ms(WinPhoneMotion.entranceOutDuration);
  final double inMs = _ms(WinPhoneMotion.entranceInDuration);
  return AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (BuildContext context, Widget? child) {
      final bool back = _back(animation);
      final double ms = (back ? 1 - animation.value : animation.value) * (outMs + inMs);
      final double outTime = (ms / outMs).clamp(0.0, 1.0);
      final double inTime = ((ms - outMs) / inMs).clamp(0.0, 1.0);
      final bool shown;
      final double offset;
      final double cover;
      if (back) {
        shown = ms < outMs;
        offset = WinPhoneMotion.entranceOffset * WinPhoneMotion.entranceOutCurve.transform(outTime);
        cover = 1 - WinPhoneMotion.entranceInCurve.transform(inTime);
      } else {
        shown = ms >= outMs;
        offset = WinPhoneMotion.entranceOffset * (1 - WinPhoneMotion.entranceInCurve.transform(inTime));
        cover = WinPhoneMotion.entranceOutCurve.transform(outTime);
      }
      final Color background = WinPhoneTheme.of(context).background;
      return Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          Positioned.fill(
            child: ColoredBox(color: background.withValues(alpha: background.a * cover.clamp(0.0, 1.0))),
          ),
          Opacity(
            opacity: shown ? 1 : 0,
            child: Transform.translate(offset: Offset(0, offset), child: child),
          ),
        ],
      );
    },
  );
}
