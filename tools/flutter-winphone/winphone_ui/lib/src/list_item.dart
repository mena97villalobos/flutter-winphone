import 'package:flutter/widgets.dart';

import 'margin.dart';
import 'theme.dart';
import 'tilt.dart';

/// A Windows Phone list item: a large title over a subtle line, with the
/// tilt effect and no pressed or selected color.
///
/// Lists show hierarchy through text size and color, never through a
/// selected background (docs/design-language.md sections 3.3 and 5.6, S12,
/// [verified: primary source via blog]). The layout is the item template of
/// the WP8 data-bound app (S38, WP80 DataboundApp MainPage.xaml:51-57,
/// [verified: primary source]): the title in the ExtraLarge style with its
/// 12 px side margins, the subtitle in the Subtle style with the margin
/// 12, -6, 12, 0, and 17 px under the item. That template's list has the
/// margin 0, 0, -12, 0, so items reach 12 px past the page's right content
/// margin; give the list that room in the app if you want it. The [leading]
/// widget and its place have no source [inference].
class WinPhoneListItem extends StatelessWidget {
  /// Creates a list item.
  const WinPhoneListItem({
    super.key,
    required this.title,
    this.subtitle,
    this.subtitleSpan,
    this.leading,
    this.onTap,
    this.enabled = true,
  }) : assert(subtitle == null || subtitleSpan == null, 'Give subtitle or subtitleSpan, not both.');

  /// The main line, usually lowercase.
  final String title;

  /// The second line, in the subtle color.
  final String? subtitle;

  /// The second line as styled text, in place of [subtitle]. Spans start in
  /// the subtle style, so a span can mark a word with the accent or the
  /// foreground, as the phone's mail list marks the sender.
  final InlineSpan? subtitleSpan;

  /// A widget left of the text, such as a tile or picture.
  final Widget? leading;

  /// Called on tap.
  final VoidCallback? onTap;

  /// Whether the item reacts to touch. Disabled items draw at 0.4 opacity,
  /// the WP8.1 list item's value (docs/design-language.md section 5.6, S34);
  /// the WP8 template gives none [inference].
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final WinPhoneThemeData theme = WinPhoneTheme.of(context);
    final bool active = enabled && onTap != null;
    Widget content = Padding(
      padding: const EdgeInsets.only(bottom: 17),
      child: Row(
        children: <Widget>[
          if (leading != null)
            Padding(
              padding: const EdgeInsets.only(left: WinPhoneThemeData.margin),
              child: leading,
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: WinPhoneThemeData.margin),
                  child: Text(title, style: theme.textTheme.extraLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                if (subtitle != null || subtitleSpan != null)
                  XamlMargin(
                    margin: const EdgeInsets.fromLTRB(12, -6, 12, 0),
                    child: Text.rich(subtitleSpan ?? TextSpan(text: subtitle), style: theme.textTheme.subtle),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!enabled) {
      content = Opacity(opacity: 0.4, child: content);
    }
    return Semantics(
      button: onTap != null,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: WinPhoneTilt(enabled: active, child: content),
      ),
    );
  }
}
