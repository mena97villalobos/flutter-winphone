import 'package:flutter/widgets.dart';

import 'theme.dart';
import 'typography.dart';

/// Selection handles in the Windows Phone style: an accent circle under each
/// end of the selection, and under the caret when the caret can be dragged.
///
/// docs/design-language.md has no source for the handles, so the round shape,
/// the 20 px circle, the 40 px touch box and the accent color are all our
/// choice [inference]. The color leans on the rule that the accent singles out
/// items of interest (docs/design-language.md section 3.3, S2).
///
/// The menu comes from [EditableText.contextMenuBuilder] instead, so pair
/// these handles with [WinPhoneTextSelectionToolbar].
class WinPhoneTextSelectionControls extends TextSelectionControls with TextSelectionHandleControls {
  /// Diameter of the visible circle [inference].
  static const double handleDiameter = 20;

  /// Width and height of the box that takes the drag, so a fingertip can
  /// catch the small circle [inference].
  static const double handleTouchSize = 40;

  @override
  Size getHandleSize(double textLineHeight) => const Size.square(handleTouchSize);

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) => const Offset(handleTouchSize / 2, 0);

  @override
  Widget buildHandle(BuildContext context, TextSelectionHandleType type, double textLineHeight, [VoidCallback? onTap]) {
    return SizedBox.square(
      dimension: handleTouchSize,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: onTap,
        child: CustomPaint(painter: _HandlePainter(WinPhoneTheme.of(context).accent)),
      ),
    );
  }
}

/// The shared [WinPhoneTextSelectionControls].
final TextSelectionControls winPhoneTextSelectionControls = WinPhoneTextSelectionControls();

class _HandlePainter extends CustomPainter {
  const _HandlePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const double radius = WinPhoneTextSelectionControls.handleDiameter / 2;
    canvas.drawCircle(Offset(size.width / 2, radius), radius, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HandlePainter oldDelegate) => color != oldDelegate.color;
}

/// The cut, copy, paste and select all menu of a text selection, drawn as a
/// Windows Phone menu flyout: page-colored background, a foreground border,
/// square corners and lowercase items stacked one per line.
///
/// The colors are the WP8.1 menu flyout brushes (docs/design-language.md
/// section 3.1, S33, [verified: primary source]). The rest is our choice
/// [inference]: the 3 px border is PhoneBorderThickness (S31) used on a menu,
/// lowercase items borrow the app bar menu rule (S7), and the items stacked one
/// per line, their sizes, the 160 px minimum width, the accent fill on press
/// and the place above the selection have no source.
///
/// It shows only cut, copy, paste and select all; other items, such as share,
/// are dropped because the phone's runner does not answer them.
class WinPhoneTextSelectionToolbar extends StatelessWidget {
  /// Creates a menu at [anchors] with [buttonItems].
  ///
  /// [follows] is the box the menu's overlay entry is attached to, when the
  /// menu is built inside [EditableText.contextMenuBuilder]; leave it null for
  /// a menu placed straight in an [Overlay].
  const WinPhoneTextSelectionToolbar({super.key, required this.anchors, required this.buttonItems, this.follows});

  /// Creates the menu for an [EditableText], from its selection and items.
  WinPhoneTextSelectionToolbar.editableText({super.key, required EditableTextState editableTextState})
    : anchors = anchorsFor(editableTextState),
      buttonItems = editableTextState.contextMenuButtonItems,
      follows = editableTextState.context.findRenderObject() as RenderBox?;

  /// The top and bottom middle of [editableTextState]'s selection, in global
  /// coordinates.
  ///
  /// [EditableTextState.contextMenuAnchors] adds the selection's local offsets
  /// to the box's global origin, which is wrong under [WinPhoneScale]; this
  /// maps them through the box's transform instead.
  static TextSelectionToolbarAnchors anchorsFor(EditableTextState editableTextState) {
    final editable = editableTextState.renderEditable;
    final TextSelection selection = editableTextState.textEditingValue.selection;
    if (editable.lastSecondaryTapDownPosition != null || !editable.hasSize || !selection.isValid) {
      return editableTextState.contextMenuAnchors;
    }
    final (startGlyphHeight: double startHeight, endGlyphHeight: double endHeight) = editableTextState
        .getGlyphHeights();
    final List<TextSelectionPoint> points = editable.getEndpointsForSelection(selection);
    final Offset first = points.first.point;
    final Offset last = points.last.point;
    final bool multiline = last.dy - first.dy > endHeight / 2;
    final double middle = multiline ? editable.size.width / 2 : (first.dx + last.dx) / 2;
    final double height = editable.size.height;
    return TextSelectionToolbarAnchors(
      primaryAnchor: editable.localToGlobal(Offset(middle, (first.dy - startHeight).clamp(0, height))),
      secondaryAnchor: editable.localToGlobal(Offset(middle, last.dy.clamp(0, height))),
    );
  }

  /// Where the selection is, in global coordinates. The menu sits above
  /// [TextSelectionToolbarAnchors.primaryAnchor], or below the secondary
  /// anchor when it does not fit above.
  final TextSelectionToolbarAnchors anchors;

  /// The items. Only those of the cut, copy, paste and select all kinds show.
  final List<ContextMenuButtonItem> buttonItems;

  /// The box the overlay entry follows, or null.
  final RenderBox? follows;

  /// Space between the menu and the line it points at [inference].
  static const double gap = 8;

  /// Smallest width of the menu [inference].
  static const double minWidth = 160;

  static const List<ContextMenuButtonKind> _kinds = <ContextMenuButtonKind>[
    ContextMenuButtonKind.cut,
    ContextMenuButtonKind.copy,
    ContextMenuButtonKind.paste,
    ContextMenuButtonKind.selectAll,
  ];

  static String _label(BuildContext context, ContextMenuButtonItem item) {
    final WidgetsLocalizations strings = WidgetsLocalizations.of(context);
    final String label = switch (item.kind) {
      ContextMenuButtonKind.cut => strings.cutButtonLabel,
      ContextMenuButtonKind.copy => strings.copyButtonLabel,
      ContextMenuButtonKind.paste => strings.pasteButtonLabel,
      _ => strings.selectAllButtonLabel,
    };
    return label.toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final List<ContextMenuButtonItem> items = buttonItems
        .where((ContextMenuButtonItem item) => _kinds.contains(item.kind))
        .toList();
    if (items.isEmpty) {
      return const SizedBox.shrink();
    }
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final RenderBox? overlay = Overlay.maybeOf(context, rootOverlay: true)?.context.findRenderObject() as RenderBox?;
    Offset toLocal(Offset global) => overlay != null && overlay.hasSize ? overlay.globalToLocal(global) : global;

    // The entry is drawn in the followed box's space, shifted back by that
    // box's global origin; under a scale those two do not cancel, so undo the
    // shift here and place the menu in overlay coordinates.
    Offset shift = Offset.zero;
    final RenderBox? target = follows;
    if (target != null && target.attached && target.hasSize && overlay != null && overlay.hasSize) {
      shift = target.localToGlobal(Offset.zero) - target.localToGlobal(Offset.zero, ancestor: overlay);
    }

    final double top = MediaQuery.paddingOf(context).top + WinPhoneThemeData.margin;
    final Offset inset = Offset(WinPhoneThemeData.margin, top);
    final Offset above = toLocal(anchors.primaryAnchor) - const Offset(0, gap) - inset;
    final Offset below =
        toLocal(anchors.secondaryAnchor ?? anchors.primaryAnchor) +
        const Offset(0, WinPhoneTextSelectionControls.handleDiameter + gap) -
        inset;

    return Transform.translate(
      offset: shift,
      child: Padding(
        padding: EdgeInsets.fromLTRB(WinPhoneThemeData.margin, top, WinPhoneThemeData.margin, WinPhoneThemeData.margin),
        child: CustomSingleChildLayout(
          delegate: TextSelectionToolbarLayoutDelegate(anchorAbove: above, anchorBelow: below),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: minWidth),
            child: IntrinsicWidth(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: theme.background,
                  border: Border.all(color: theme.foreground, width: WinPhoneThemeData.borderThickness),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(WinPhoneThemeData.borderThickness),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      for (final ContextMenuButtonItem item in items)
                        _MenuItem(label: _label(context, item), onPressed: item.onPressed),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuItem extends StatefulWidget {
  const _MenuItem({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  State<_MenuItem> createState() => _MenuItemState();
}

class _MenuItemState extends State<_MenuItem> {
  bool _pressed = false;

  void _setPressed(bool pressed) {
    if (pressed != _pressed) {
      setState(() => _pressed = pressed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapCancel: () => _setPressed(false),
        onTapUp: (_) => _setPressed(false),
        onTap: widget.onPressed,
        child: ColoredBox(
          color: _pressed ? theme.accent : const Color(0x00000000),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: WinPhoneThemeData.margin, vertical: 8),
            child: Text(
              widget.label,
              maxLines: 1,
              style: theme.textTheme.normal.copyWith(
                fontSize: WinPhoneFontSize.mediumLarge,
                color: _pressed ? theme.pressedForeground : theme.foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
