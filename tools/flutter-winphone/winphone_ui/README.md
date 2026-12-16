# winphone_ui

Flutter widgets with the Windows Phone look, in the way Material and Cupertino give Android and iOS theirs. The package imports `package:flutter/widgets.dart` and nothing from Material or Cupertino, so it builds on the Flutter checkout with the `TargetPlatform.windowsPhone` patch (docs/how-it-works.md), where the stock Material packages do not compile.

The design source is [docs/design-language.md](../../../docs/design-language.md). Every number below comes from there, with the doc's tag: `[verified: primary source]` for the WP8 and WP8.1 SDK files, the Windows Phone Toolkit, WinUI's phone code and Microsoft pages, `[community claim]` and `[inference]` for the rest. Sizes are in WP8 pixels on the 480-wide screen. Sizes from WP8.1 (WinRT) sources are multiplied by 1.25, as Microsoft's porting guide gives the ratio between the two (S45). The gallery in `example/` ran on a Lumia 920 on 2026-12-11; docs/how-it-works.md "winphone_ui on the phone" has what was and was not checked there.

## Use

```yaml
dependencies:
  winphone_ui:
    path: ../winphone_ui
```

```dart
import 'package:flutter/widgets.dart';
import 'package:winphone_ui/winphone_ui.dart';

void main() {
  runApp(WinPhoneApp(
    theme: WinPhoneThemeData.dark(accent: WinPhoneAccent.lime.color),
    home: WinPhonePage(
      appTitle: 'my app',
      title: 'hello',
      body: WinPhoneButton(onPressed: () {}, child: const Text('tap me')),
    ),
  ));
}
```

## What is in it

| Piece | What it does | Based on |
|---|---|---|
| `WinPhoneThemeData`, `WinPhoneTheme` | Dark or light base theme plus an accent, as an `InheritedWidget`. Colors are the WP8 `Phone*Color` values, except the light theme's subtle text: #99000000 instead of S31's #66000000. On white, S31's value gives about 2.8:1 and this one 5.7:1 (WCAG contrast formula). `WinPhoneTheme.of` falls back to dark with the cyan accent. | S31 [verified: primary source]; the light subtle color is a contrast decision |
| `WinPhoneAccent` | The 20 WP8 accent colors, lime to taupe. The theme takes any `Color`, since operators could add one more. | S31 [verified: primary source] |
| `WinPhoneTextTheme`, `WinPhoneFontSize`, `WinPhoneFontWeight` | The WP8 type ramp (Normal 20, Small 18.667, Title3 22.667, Large 32, ExtraLarge 42.667, Title1 72, Huge 186.667) and its styles, with Segoe WP's line height of 1.33. The faces' weights are Light 300 and Semilight 350, and the package asks for those weights. | S2, S40 [verified: primary source]; the faces drawn on the 920 [verified: phone frames] |
| `WinPhoneTilt` | Press feedback: the child turns toward the finger by up to 0.3 rad split across the two axes and sinks up to 25 px, less toward the corners. It holds 200 ms after release, then flattens in 100 ms, linearly unless `useLogarithmicEase` is set. A finger that leaves the child flattens it the same way; coming back tilts it again. | S41 Toolkit TiltEffect [verified: primary source] |
| `WinPhoneButton` | 3 px foreground outline, Semibold 22.667, padding 10, 5, 10, 6. Pressed, it fills with the accent and the text turns white. Tilts. | S31 [verified: primary source] |
| `WinPhoneToggleSwitch` | The Toolkit's WP8 switch: header, On or Off in Light 32, an 89 x 34 track with a 20 x 38 thumb that moves 69 px in 50 ms with an exponential ease (exponent 15). Margin 12, 5, 12, 42. Tap or drag. Tilts. | S41 Toolkit Generic.xaml [verified: primary source] |
| `WinPhoneCheckBox` | 32 px box, 3 px border, check or indeterminate mark, accent fill while pressed, label 12 px to the right. Optional third state. Tilts. | S31 [verified: primary source] |
| `WinPhoneTextBox` | `EditableText` in the WP8 text box colors and sizes: MediumLarge text, 3 px border, padding 3, 4 inside it, 12 px around it. Accent border while focused. Round selection handles and a copy and paste menu. Tilts while unfocused. | S31 [verified: primary source]; the handles and the menu layout [inference] |
| `WinPhoneListItem` | The WP8 data-bound template: ExtraLarge title, subtle line with the margin 12, -6, 12, 0, 17 px under each item. The subtle line takes a `String` or, as `subtitleSpan`, an `InlineSpan` that starts in the subtle style. No pressed or selected color, tilt only. Disabled items at 0.4 opacity. | S38 [verified: primary source]; S12, S34 |
| `WinPhonePivot` | Uppercase app title at 24, 17; lowercase Semilight 72 headers starting at 21 and 22 apart, sliding with the pages; the selected header at full opacity and the others at 0.4 (dark) or 0.23144 (light). Wraps from the last page to the first. Tap a header to go to its page. | S31, S37, S5 [verified: primary source]; the header row motion [inference] |
| `WinPhonePanorama`, `WinPhoneHub` | The WP8 panorama (title Light 170 at 10, -34; section titles Semilight 66 with the margin 12, -2, 0, 38) and the WP8.1 hub (its template's sizes times 1.25). The background and title move at the WP8 Panorama's speeds, worked out from their widths (`backgroundWidth` sets the background's); section titles move with their sections. The panorama wraps, and the hub wraps from three sections. `nativeBackground` has the runner draw and move an asset image on the GPU. | S37 (templates and IL), S33, S6, S48 [verified: primary source]; the hub's speeds and its wrap from three sections [inference] |
| `WinPhoneAppBar` | 72 px chrome bar with one to four circled buttons (48 px icon, 26 px glyph), and an ellipsis that slides the bar up to show lowercase labels and menu items. A standard and a minimized mode; a column along the side in landscape. Pressed circles fill; no tilt. | S7, S34, S43, S44 [verified: primary source]; the 3 px stroke and the expand time [inference] |
| `WinPhoneGlyph` | Ten line glyphs (add, minus, check, close, search, refresh, back, next, settings, download) drawn as paths. Subclass it for more. No Microsoft artwork. | docs/design-language.md section 7 |
| `WinPhoneProgressBar`, `WinPhoneProgressDots` | The determinate bar: a 4 px accent fill on a 4 px track in the 10 percent foreground color, 12 px in from each side. The indeterminate dots: five 4 px accent squares that run in from the left, hold in the middle and run out to the right, 167 ms apart, on a 3.917 s cycle. One painter and one controller inside a `RepaintBoundary`. | S31, S34 [verified: primary source]; the dots' gap and the drift while they hold [inference] |
| `WinPhoneMessageDialog`, `showWinPhoneMessageDialog` | Message box content for `WinPhoneSwivelRoute`: a full-width chrome panel, title Semibold 32, body Normal 20; one button at the left, several sharing the width. The route draws the 60 percent dim. | S33, S34 [verified: primary source]; S12 [community claim] for the button layout; the padding [inference] |
| `WinPhoneTurnstilePageRoute`, `WinPhoneFeather` | The Toolkit's turnstile: the old page turns out to 50 degrees in 250 ms, then the new one turns in from -80 degrees in 350 ms, both with exponential eases (exponent 6). `WinPhoneFeather` items turn one after another, 40 ms apart turning in and 50 ms turning out, each about an axis a fifth of its width to its left. | S41 Toolkit storyboards [verified: primary source]; fitting the stagger into the route's 600 ms [inference] |
| `WinPhoneEntrancePageRoute` | The entrance: the old page fades out over 150 ms, then the new page appears 175 px down and slides up over 300 ms. | S42 WinUI phone code [verified: primary source], times 1.25 |
| `WinPhoneSwivelRoute`, `WinPhoneSlidePageRoute` | The Toolkit's swivel: a dialog at the top turns in about its middle from -45 degrees over 350 ms over a still, dimmed page, and turns out in 250 ms (`WinPhoneSwivelMode`: backward for message boxes, forward, full screen). The Toolkit's slide: 200 px with a fade, 350/250 ms up and down, 500/300 ms left and right. | S41 storyboards [verified: primary source]; S12, S24 |
| `WinPhoneApp`, `WinPhonePage` | A `WidgetsApp` with the theme above every route and the turnstile as the default route; a page with the WP8 title panel (12, 17, 0, 28, page title at 9, -7), content margins and an app bar slot. | S38 [verified: primary source] |
| `WinPhoneScale` | Lays pages out 480 wide and scales them to the screen. | S45 [verified: primary source] |
| `WinPhoneMotion` | The curves, durations and tilt constants in one place, so a phone measurement can change them. | as above |

## Fonts

The package bundles no font. Segoe WP, Segoe UI and the Segoe icon fonts are Microsoft's and may not be redistributed (docs/design-language.md section 8.2). Text uses the platform's default family. To ask for the phone's own font, pass a family:

```dart
WinPhoneThemeData.dark(fontFamily: 'Segoe WP', fontFamilyFallback: const ['Segoe UI'])
```

On the 920, text with no family draws in the phone's system font, and the weight picks the face: 100-325 the light one, 350 and 375 the semilight one, 400 the regular one. `WinPhoneFontWeight` asks for 300 and 350, the faces' own weights. Asking for 'Segoe WP Semilight', 'Segoe UI Semilight' or 'Segoe WP Light' by family name draws the regular face, so pass a weight. Stroke widths at 42.667: 3-4 px for 100-325, 5 px for 350-375, 6 px for 400, 8-9 px for 500-600, 11-12 px for 700.

## The gallery

`example/` is a gallery app: a pivot with list items, the type ramp and the 20 accents; a controls page reached by turnstile; a feedback page with the progress bar, the dots, both dialog layouts, a rich subtitle and the settings and download glyphs; a page reached by the slide-up entrance; and an app bar that switches the theme and the accent. The pivot holds no switches or text boxes, following Microsoft's rule against them (S5).

On the 920, from `example/`:

```powershell
flutter-winphone create
flutter-winphone run
```

`example/` has no desktop platform folders. Add one with `flutter create --platforms=windows .` to run it in a window.

## Tests

```powershell
flutter test
flutter test --dart-define=flutter.windows_phone=true
```

Both runs pass in the package (157 tests) and in `example/` (5 tests). The second run makes `defaultTargetPlatform` return `windowsPhone`. `flutter analyze` reports no issues in either. The tests pump each widget, tap or drag it, and check theme lookup, colors, sizes, tilt transforms and route transforms. They use Flutter's test font, so they say nothing about how text looks.

## Size and the keyboard

`WinPhoneApp` lays pages out in the 480-wide space the sizes are given in, and scales them to the screen (`WinPhoneScale`). Windows 10 Mobile reports a pixel ratio of 2.25 on a Lumia 920, a 341-wide screen; without the scale every size came out 1.41 times too large there. Below `WinPhoneApp`, `MediaQuery` describes the 480-wide space: on the 920 its size is 480 x 800 and its pixel ratio 1.6. Pass `designWidth: null` to lay pages out in the screen's own logical pixels.

While the on-screen keyboard is up, `WinPhonePage` keeps the page's height and pans it up inside the space above the keyboard until the focused field shows, so the title can leave the screen. Windows Phone's Silverlight frame does the same: a Microsoft blog post from about 2010, the Windows Phone 7 era, says the system moves the root frame with a TranslateTransform so the text box stays visible (https://learn.microsoft.com/en-gb/archive/blogs/jaimer/guessing-if-the-sip-is-visible-in-a-windows-phone-application, [community claim]). That WP8 keeps this is [inference]. The keyboard covers the app bar. On the 920 a text box low on the controls page stays in view in portrait (272 px keyboard) and landscape (214 px keyboard).

## Not done

- No continuum transition and no tiles. docs/design-language.md has the continuum and tile numbers.
- No progress ring, no paused or error state for the progress bar, and no fade when the dots stop. The dots use the WP8.1 timing because WP8 keeps its own in Microsoft.Phone.dll.
- The swivel in and out of the message dialog has not been timed on the phone, and the light theme's new subtle color has not been looked at there. The other new widgets drew as designed on the 920 (2026-12-12, gallery release build, frames read through the test server), and with the dots running 894 of 914 frames in a 30 s run took one vsync.
- The S-curve, the app bar's expand time and the 95 px space under scrolling content have no primary source yet.
- No check on the phone of any timing, angle or size marked [inference].
- Motion was slow on the 920 with the software renderer: most frames took 2 or more vsyncs. The figures in this paragraph and in the check list below come from before the engine change of 2026-12-11. The panorama, with its full-screen gradient, is the slowest. Panorama swipes on the 920 (2026-12-11), median frame interval over each 20 s run, two runs each: 66-72 ms with the demo's gradient, 22-26 ms with a solid color, 18-22 ms with no background, 65-79 ms with the gradient moved by a transform over its own layer, and 92-93 ms with the gradient drawn from a cached bitmap. So a full-screen background that is not a solid color costs about 45-50 ms a frame on the software renderer. Flutter's raster cache seems not to keep a layer with a single gradient or image [inference]. `nativeBackground` moves the panorama's image to the GPU: the runner draws it under the Flutter frame, which the panorama clears over it. Gallery panorama swipes on the 920 then ran at a 17.6 ms median (2026-12-11). While the page turns in or out or lies under another page, the panorama draws its Flutter `background` instead, at the slow speed. Transitions that blend the whole screen (the swivel's dimmed barrier, fades) took 50-90 ms of raster a frame until the engine kept Skia's 8-bit pipeline and the host had Skia draw into the heap; with both, a probe's barrier and fade frames took 29-51 ms and gallery pivot swipes ran at a 17 ms median (2026-12-11, docs/engine.md in the tool's repository).

## Check on the phone

- Done on the 920 on 2026-12-11, gallery build with the test server:
  - Pivot wrap: a right swipe on the first page lands on the last.
  - Panorama: title, section and the minimized app bar draw; a swipe moves the layers.
  - Text selection: a long press in the middle of "quick" selected it, and the phone's text box received the same selection and kept it after the release. A press on the word's last pixels first selected the word, then moved to the space after it on release, and typed text replaced that space. No handle was dragged on the phone.
  - Swivel: the message box swivels in over a dimmed page.
  - Read-only text box: the gray box with grey text, after a fix (it drew nothing before).
  - Frame rates, as median frame intervals over each 15-25 s run, which includes idle time: turnstile then feather 45 ms, turnstile then swivel 83 ms, pivot swipe 34 ms, panorama swipe 85 ms. Frames during the transition alone were not separated out.
  - The controls page with the changed toggle, check box and text box values, the entrance page, and the side app bar in landscape all draw.
- Also on the 920: dragging the end handle extends the selection, the phone's text box follows, and typed text replaces it. Rechecked after the keyboard change to `WinPhonePage`.
- Also on the 920: the four slide routes open their pages (up and right checked by frame, all four with no exceptions).
- Also on the 920: with short headers that fit the screen ("all new old" in the gallery's short pivot), a frame taken mid-swipe shows "all" leaving at the left and its faded copy arriving after "old". Before this, the wrapping header vanished at one end and appeared at the other. Whether the phone's own pivot does the same is not checked [inference].
- Also on the 920: the gallery panorama's `nativeBackground`. The runner loaded the 1600 x 1280 image and placed it at 684.4 x 547.6 view pixels. Over two swipes the pan moved it about 92 view pixels. At rest, 93.5% of the last frame was clear, 90% after three vertical drags in the first section's list, and none after going back. A photo of a probe app showed an image under the frame, tinted under a half-transparent band. Not judged by eye yet: the gallery panorama itself, whether the pan keeps step with the Flutter layers, the swap between the Flutter-drawn and the native image when a turn starts or ends, and a rotation.
- Not yet on the phone: the hub (it needs the 1020).
- Done on the 920 earlier on 2026-12-11, before the values from docs/22 changed the controls (docs/how-it-works.md): the font, the pixel ratio (2.25, now scaled to the 480-wide space), the tilt while held, the keyboard over the text box, and the pivot drag (about 24 fps on the software renderer).
- How the turnstile and entrance compare with built-in apps on the 1020.
- Whether scrolling a list should flatten a held tilt: the package keeps the tilt until the finger leaves the item.
