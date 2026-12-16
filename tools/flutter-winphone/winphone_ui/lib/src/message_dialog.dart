import 'package:flutter/widgets.dart';

import 'swivel.dart';
import 'theme.dart';
import 'typography.dart';

/// The content of a Windows Phone message box: a full-width chrome panel with
/// a title, a body and its buttons, for a [WinPhoneSwivelRoute].
///
/// The panel is the chrome color, which the WP8.1 ContentDialog uses over its
/// 60 percent dim (docs/design-language.md section 5.10, S33, S34, [verified:
/// primary source]); [WinPhoneSwivelRoute] draws that dim. The title is
/// Semibold 32 and the body Normal 20, the WP8 Large and Normal sizes (S31).
/// A single button sits at the left and several share the width, centered
/// (S12, [community claim]). The panel's padding is [inference].
///
/// [showWinPhoneMessageDialog] pushes one in a swivel route.
class WinPhoneMessageDialog extends StatelessWidget {
  /// Creates the dialog content. [actions] are usually [WinPhoneButton]s that
  /// pop the route with a result.
  const WinPhoneMessageDialog({super.key, this.title, this.content, this.actions = const <Widget>[]});

  /// The title line, if any.
  final String? title;

  /// The body. A [Text] here gets the Normal 20 style.
  final Widget? content;

  /// The buttons, left to right.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final String? title = this.title;
    final Widget? content = this.content;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: title,
      child: SizedBox(
        width: double.infinity,
        child: ColoredBox(
          color: theme.chrome,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 32, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: WinPhoneThemeData.margin),
                    child: Text(title, style: theme.textTheme.large.copyWith(fontWeight: WinPhoneFontWeight.semibold)),
                  ),
                if (content != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(12, title != null ? 12 : 0, 12, 0),
                    child: DefaultTextStyle(style: theme.textTheme.normal, child: content),
                  ),
                if (actions.length == 1)
                  Align(alignment: Alignment.centerLeft, child: actions.single)
                else if (actions.isNotEmpty)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[for (final Widget action in actions) Expanded(child: action)],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a [WinPhoneMessageDialog] in a [WinPhoneSwivelRoute] and returns the
/// value its route is popped with.
Future<T?> showWinPhoneMessageDialog<T>(
  BuildContext context, {
  String? title,
  Widget? content,
  required List<Widget> Function(BuildContext context) actions,
  bool barrierDismissible = false,
}) {
  return Navigator.of(context).push<T>(
    WinPhoneSwivelRoute<T>(
      barrierDismissible: barrierDismissible,
      barrierLabel: barrierDismissible ? 'dismiss' : null,
      builder: (BuildContext context) =>
          WinPhoneMessageDialog(title: title, content: content, actions: actions(context)),
    ),
  );
}
