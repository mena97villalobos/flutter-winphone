import 'package:flutter/widgets.dart';

import 'text_selection.dart';
import 'theme.dart';
import 'tilt.dart';
import 'typography.dart';

/// A Windows Phone text box: a filled box with a 3 px border that turns
/// white, or clear in the light theme, with an accent border while it has
/// focus.
///
/// Colors are the WP8 `PhoneTextBox*` resources (docs/design-language.md
/// section 3.1, S31, [verified: primary source]). The sizes are the WP8
/// TextBox template's (S31, System.Windows.xaml:510-592 and
/// ThemeResources.xaml:183, 194 and 198, [verified: primary source]): text
/// at MediumLarge, 25.333 px; inside the 3 px border, a padding of 2 plus
/// the inner margin 1, 2; and around the box the 12 px touch overhang on
/// every side. The header's place has no source [inference]. Pressing the
/// box tilts it.
///
/// A tap places the caret, and a long press or double tap selects a word.
/// Accent handles under the selection ends and the caret drag them, and the
/// cut, copy, paste and select all menu is a [WinPhoneTextSelectionToolbar].
class WinPhoneTextBox extends StatefulWidget {
  /// Creates a text box.
  const WinPhoneTextBox({
    super.key,
    this.controller,
    this.focusNode,
    this.header,
    this.placeholder,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.obscureText = false,
    this.readOnly = false,
    this.enabled = true,
    this.selectionControls,
    this.contextMenuBuilder = defaultContextMenuBuilder,
  });

  /// The menu [contextMenuBuilder] builds unless told otherwise.
  static Widget defaultContextMenuBuilder(BuildContext context, EditableTextState editableTextState) {
    return WinPhoneTextSelectionToolbar.editableText(editableTextState: editableTextState);
  }

  /// Holds the text. One is made if null.
  final TextEditingController? controller;

  /// Focus of the box. One is made if null.
  final FocusNode? focusNode;

  /// Text above the box.
  final String? header;

  /// Text shown while the box is empty.
  final String? placeholder;

  /// Called on every edit.
  final ValueChanged<String>? onChanged;

  /// Called when the user submits from the keyboard.
  final ValueChanged<String>? onSubmitted;

  /// The keyboard to ask for.
  final TextInputType? keyboardType;

  /// Whether to hide the text, for passwords.
  final bool obscureText;

  /// Whether the text can be selected but not edited.
  final bool readOnly;

  /// Whether the box takes input at all.
  final bool enabled;

  /// Builds the selection handles. Null means [winPhoneTextSelectionControls].
  final TextSelectionControls? selectionControls;

  /// Builds the menu shown for a selection, or null for no menu.
  final EditableTextContextMenuBuilder? contextMenuBuilder;

  @override
  State<WinPhoneTextBox> createState() => _WinPhoneTextBoxState();
}

class _WinPhoneTextBoxState extends State<WinPhoneTextBox> implements TextSelectionGestureDetectorBuilderDelegate {
  TextEditingController? _ownController;
  FocusNode? _ownFocusNode;
  bool _showSelectionHandles = false;
  late final TextSelectionGestureDetectorBuilder _gestures = TextSelectionGestureDetectorBuilder(delegate: this);

  @override
  final GlobalKey<EditableTextState> editableTextKey = GlobalKey<EditableTextState>();

  @override
  bool get forcePressEnabled => false;

  @override
  bool get selectionEnabled => widget.enabled;

  TextEditingController get _controller => widget.controller ?? (_ownController ??= TextEditingController());

  FocusNode get _focusNode => widget.focusNode ?? (_ownFocusNode ??= FocusNode());

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_rebuild);
    _controller.addListener(_rebuild);
  }

  @override
  void didUpdateWidget(WinPhoneTextBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocusNode)?.removeListener(_rebuild);
      _focusNode.addListener(_rebuild);
    }
    if (oldWidget.controller != widget.controller) {
      (oldWidget.controller ?? _ownController)?.removeListener(_rebuild);
      _controller.addListener(_rebuild);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_rebuild);
    _controller.removeListener(_rebuild);
    _ownFocusNode?.dispose();
    _ownController?.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  // The same rules as Flutter's TextField, so the handles appear after a
  // touch but not after keyboard input.
  bool _shouldShowSelectionHandles(SelectionChangedCause? cause) {
    if (!_gestures.shouldShowSelectionToolbar || !_gestures.shouldShowSelectionHandles) {
      return false;
    }
    if (cause == SelectionChangedCause.keyboard || !widget.enabled) {
      return false;
    }
    if (widget.readOnly && _controller.selection.isCollapsed) {
      return false;
    }
    return cause == SelectionChangedCause.longPress || _controller.text.isNotEmpty;
  }

  void _handleSelectionChanged(TextSelection selection, SelectionChangedCause? cause) {
    final bool show = _shouldShowSelectionHandles(cause);
    if (show != _showSelectionHandles) {
      setState(() => _showSelectionHandles = show);
    }
    if (cause == SelectionChangedCause.longPress) {
      editableTextKey.currentState?.bringIntoView(selection.extent);
    }
  }

  void _handleSelectionHandleTapped() {
    if (_controller.selection.isCollapsed) {
      editableTextKey.currentState?.toggleToolbar();
    }
  }

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final bool focused = _focusNode.hasFocus;
    final Color fill;
    final Color border;
    if (!widget.enabled) {
      fill = const Color(0x00000000);
      border = theme.disabled;
    } else if (widget.readOnly) {
      // The WP8 TextBox ReadOnly state keeps PhoneTextBoxBrush for the box and greys the text
      // (System.Windows.xaml, TextBox style, ReadOnly state) [verified: primary source].
      fill = theme.textBox;
      border = theme.textBox;
    } else if (focused) {
      fill = theme.textBoxEditBackground;
      border = theme.accent;
    } else {
      fill = theme.textBox;
      border = theme.textBox;
    }
    final TextStyle style = theme.textTheme.normal.copyWith(
      fontSize: WinPhoneFontSize.mediumLarge,
      color: !widget.enabled
          ? theme.disabled
          : widget.readOnly
          ? theme.textBoxReadOnly
          : theme.textBoxForeground,
    );
    final Widget editable = EditableText(
      key: editableTextKey,
      controller: _controller,
      focusNode: _focusNode,
      style: style,
      cursorColor: theme.textBoxForeground,
      backgroundCursorColor: theme.disabled,
      selectionColor: theme.accent.withValues(alpha: 0.6),
      keyboardType: widget.keyboardType,
      obscureText: widget.obscureText,
      readOnly: widget.readOnly || !widget.enabled,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
      rendererIgnoresPointer: true,
      enableInteractiveSelection: widget.enabled,
      selectionControls: widget.enabled ? widget.selectionControls ?? winPhoneTextSelectionControls : null,
      contextMenuBuilder: widget.contextMenuBuilder,
      showSelectionHandles: _showSelectionHandles,
      onSelectionChanged: _handleSelectionChanged,
      onSelectionHandleTapped: _handleSelectionHandleTapped,
    );
    return Semantics(
      textField: true,
      enabled: widget.enabled,
      label: widget.header,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (widget.header != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(widget.header!, style: theme.textTheme.subtle),
              ),
            // No tilt while focused, so taps that move the caret keep the box still.
            WinPhoneTilt(
              enabled: widget.enabled && !focused,
              child: _gestures.buildGestureDetector(
                behavior: HitTestBehavior.translucent,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 2 + 1, vertical: 2 + 2),
                  decoration: BoxDecoration(
                    color: fill,
                    border: Border.all(color: border, width: WinPhoneThemeData.borderThickness),
                  ),
                  child: Stack(
                    children: <Widget>[
                      if (widget.placeholder != null && _controller.text.isEmpty)
                        Positioned.fill(
                          child: IgnorePointer(
                            child: Text(
                              widget.placeholder!,
                              style: style.copyWith(color: style.color!.withValues(alpha: 0.5)),
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                            ),
                          ),
                        ),
                      editable,
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
