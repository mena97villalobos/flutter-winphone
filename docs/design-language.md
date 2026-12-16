# 22 The Windows Phone design language, as groundwork for a Flutter widget library

Date: 2026-12-10, updated 2026-12-11 with the WP8 SDK binaries and templates, the Windows Phone Toolkit and WinUI's phone code (S37-S47). Status: desk research only. Nothing here was built or run on a phone.

Flutter ships Material (Google) and Cupertino (Apple). This doc collects what is known about the Windows Phone look and feel, so a third library can recreate it. The short answer: layout, color, motion and behavior are documented well enough to recreate. The Segoe fonts and the Microsoft names are not ours to ship. A package with a neutral name, a bundled open font and an optional "use the system Segoe font if present" path is the safe design.

Read first: [../README.md](../README.md), [03-flutter-and-modern-frameworks.md](03-flutter-and-modern-frameworks.md), [20-flutter-windows-phone-product.md](20-flutter-windows-phone-product.md).

## 0. How to read the claims

Every claim carries a tag and a source key. The keys are defined here once, with URL and the source's date. Dates are the page's own "updated" stamp or a publication date; the archived Microsoft pages all show 2021-10-19, which is the archive migration date, not the original 2012-2014 publication date.

Tags: [verified: primary source] means a Microsoft page that Microsoft still hosts. [community claim] means a blog, forum or third-party page. [inference] means our own reasoning from the sources.

| Key | URL | Date |
|---|---|---|
| S1 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/hh202915(v=vs.105) | 2021-10-19 (archive of WP8 docs, 2012-2014) |
| S2 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/ff769552(v=vs.105) | 2021-10-19 |
| S3 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/ff402557(v=vs.105) | 2021-10-19 |
| S4 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/hh202878(v=vs.105) | 2021-10-19 |
| S5 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/hh202919(v=vs.105) | 2021-10-19 (Pivot) |
| S6 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/hh202912(v=vs.105) | 2021-10-19 (Panorama) |
| S7 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/ff431813(v=vs.105) | 2021-10-19 (App bar) |
| S8 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/jj662929(v=vs.105) | 2021-10-19 (Tiles) |
| S9 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/hh202871(v=vs.105) | 2021-10-19 (Motion) |
| S10 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/hh202917(v=vs.105) | 2021-10-19 (ProgressBar) |
| S11 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/ff941108(v=vs.105) | 2021-10-19 (Tilt effect how-to) |
| S12 | https://learn.microsoft.com/en-us/archive/blogs/africaapps/uxui-guidelines-for-windows-phone-8 | blog, comments from 2014-03; page stamped 2024-11-06 |
| S13 | https://kodyaz.com/windows-phone-8/accent-color-list-used-in-windows-phone-8.aspx | undated, copyright to 2021 |
| S14 | https://gist.github.com/alfeg/4110340 | undated copy of Microsoft's TiltEffect.cs (2010 header) |
| S15 | https://www.smashingmagazine.com/2011/12/introduction-designing-windows-phone-7-metro | 2011-12-20 |
| S16 | https://en.wikipedia.org/wiki/Metro_(design_language) | read 2026-12-10 |
| S17 | https://www.nbcnews.com/technology/no-more-metro-microsoft-because-possible-trademark-dispute-920576 | 2012-08 |
| S18 | https://learn.microsoft.com/en-us/windows/apps/design/style/typography | 2026-07-14 (current Windows) |
| S19 | https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/command-bar | 2026-10-14 |
| S20 | https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/split-view | 2026-12-08 |
| S21 | https://learn.microsoft.com/en-us/windows/apps/design/style/segoe-ui-symbol-font | read 2026-12-10 |
| S22 | https://learn.microsoft.com/en-us/typography/font-list/segoe-ui | 2025-08-08 |
| S23 | https://github.com/microsoft/Selawik | read 2026-12-10 |
| S24 | https://learn.microsoft.com/en-us/windows/apps/develop/motion/page-transitions | 2026-03-26 |
| S25 | https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/dialogs-and-flyouts/dialogs | 2026-07-17 |
| S26 | https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/semantic-zoom | 2026-12-08 |
| S27 | https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/toggles | 2026-09-21 |
| S28 | https://learn.microsoft.com/en-us/windows/apps/develop/ui/controls/date-picker | 2026-09-21 |
| S29 | https://learn.microsoft.com/en-us/windows/apps/design/layout/screen-sizes-and-breakpoints-for-responsive-design | 2026-07-14 |
| S30 | https://learn.microsoft.com/en-us/windows/apps/design/downloads/ | 2026-12-03 |
| S31 | `C:\Program Files (x86)\Microsoft SDKs\Windows Phone\v8.0\Design\` : `Dark\` and `Light\` `ThemeResources.xaml` and `System.Windows.xaml`, `AccentColors\*.xaml` (Silverlight themes of the Windows Phone SDK 8.0) | files dated 2013-01-01, read 2026-12-10 on the PC |
| S32 | `C:\Program Files (x86)\Microsoft SDKs\Windows Phone\v8.1\Design\` (same layout, installed by the WP8.1 SDK for Silverlight 8.1 apps). `ThemeResources.xaml` (root and Light) has no diff against S31 | files dated 2015-02-05 |
| S33 | `C:\Program Files (x86)\Windows Phone Kits\8.1\Include\abi\Xaml\Design\themeresources.xaml` (WinRT XAML theme dictionaries for Default=dark, Light and high contrast; Windows Phone 8.1 SDK) | file dated 2015-02-03 |
| S34 | `C:\Program Files (x86)\Windows Phone Kits\8.1\Include\abi\Xaml\Design\generic.xaml` (WinRT XAML control templates for Hub, Pivot, ToggleSwitch, ProgressBar, ProgressRing, CommandBar, ContentDialog and more; Windows Phone 8.1 SDK) | file dated 2015-02-03 |
| S35 | `C:\Program Files (x86)\Windows Kits\10\DesignTime\CommonConfiguration\Neutral\UAP\10.0.10586.0\Generic\themeresources.xaml` (Windows 10 SDK 10586, the one UWP dictionary shared by desktop and mobile; it has no phone-only overrides) | SDK release 2015-11, file dated 2016-03-28 |
| S36 | same folder, `generic.xaml` (Windows 10 SDK 10586) | same |
| S37 | `C:\Program Files (x86)\Microsoft SDKs\Windows Phone\v8.0\Tools\MDILXAPCompile\Framework\Microsoft.Phone.dll`, its embedded `generic.xaml` (WP8 Panorama, PanoramaItem, Pivot and PivotHeaderItem templates); line numbers refer to the extracted XAML | file dated 2012-09-26 |
| S38 | `C:\Program Files (x86)\Microsoft Visual Studio 14.0\Common7\IDE\WindowsPhone\ProjectTemplates\WP80\CS\1033\` (Visual Studio 2015's WP8 project templates; `DataboundApp\MainPage.xaml` and the portrait page) | files dated 2015-07-06 |
| S39 | `C:\Program Files (x86)\Microsoft SDKs\Windows Phone\v8.0\Icons\Dark\basecircle.png` (the SDK's app bar circle) | file dated 2013-01-01 |
| S40 | `C:\Windows\Fonts\SegoeWP*.ttf` on the PC (OS/2 and hhea tables of the six Segoe WP faces) | files dated 2015-02-06 |
| S41 | https://github.com/microsoftarchive/WindowsPhoneToolkit (Microsoft's archived Windows Phone Toolkit: TiltEffect.cs, the turnstile storyboards, TurnstileFeatherEffect.cs, TransitionFrame.cs, the WP8 ToggleSwitch template in Toolkit.WP8 `Themes\Generic.xaml`) | last source commit 2014-04-15 |
| S42 | https://github.com/microsoft/microsoft-ui-xaml, `dxaml/phone/lib/` (WinUI's phone transition code: ThemeTransitions.cpp, NavigateTransitionHelper.h); that this is the WP8.1 phone's code is [inference] | read 2026-12-11 |
| S43 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/ff431806(v=vs.105) | 2021-10-19 (App bar icon buttons) |
| S44 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/ff769535(v=vs.105) | 2021-10-19 (IApplicationBar) |
| S45 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/dn762319(v=win.10) | 2021-10-19 (Porting Silverlight XAML and UI to Windows Runtime 8; page ms.date 2015-10-14) |
| S46 | https://learn.microsoft.com/en-us/previous-versions/windows/apps/hh202948(v=vs.105) | 2021-10-19 (Tiles for Windows Phone 8) |
| S47 | `C:\Program Files (x86)\Windows Phone Kits\8.1\References\CommonConfiguration\Neutral\en-us\Windows.xml` (API docs of the WP8.1 SDK, including ContinuumNavigationTransitionInfo) | file dated 2015-02-03 |
| S48 | https://blogs.windows.com/windowsdeveloper/2014/07/22/tips-and-tricks-for-using-xaml-controls-in-your-universal-windows-apps/ (Windows developer blog, "Tips and tricks for using XAML controls in your universal Windows apps", by a Microsoft program manager) | 2014-07-22 |

Units. The WP8 Silverlight numbers (S31, S32, S37, S38, S41) are in view pixels, and every Windows Phone Silverlight screen is 480 of them wide. A Windows Phone Store (WinRT) app can be 384 view pixels wide on the same phone, so Microsoft's porting guide says to multiply Silverlight dimensions by 0.8 [verified: primary source, S45, 2021-10-19]. The WP8.1 WinRT numbers (S33, S34, S42) therefore come out in WP8 pixels when multiplied by 1.25 [inference, the inverse of S45's factor]. The two files agree with that: the WP8.1 page margin of 19 is about 24 in WP8 pixels and the WP8.1 pivot header of 57 is about 71, against the WP8 page indent of 24 and pivot header of 72. Do not mix two sources' geometry in one control: take one template and convert it whole.

Gaps that this pass could not close are listed in section 10. Where a value comes from memory of the WP8 SDK templates and no fetched page shows it, the text says so and tags it [inference]. Values from the SDK files on the PC (S31-S40, S47) and from Microsoft's own GitHub repositories (S41, S42) are tagged [verified: primary source] with the file key; the file is the source and its date is the SDK's release or the last commit.

## 1. Principles and the three generations

### 1.1 The principles

The design language began with Zune's 2007 refresh, shipped as "Metro" with Windows Phone 7 in 2010, and moved to Windows 8 in 2012 [community claim, S16, read 2026-12-10]. Microsoft's own WP8 guidance states the principles as motion and tangibility, with no list of slogans. The recurring ideas, with the evidence for each:

- Content before chrome. The interface is the content, with little framing, and icons only aid navigation [community claim, S15, 2011-12-20] [community claim, S16].
- Typography first. Pure type on a plain canvas, squared corners, negative space, hierarchy by size and color [community claim, S15].
- Motion as a system. Motion is a tool for "real-life tangibility". Transitions lead the user along a path, animations give local feedback, and no animation should stand out as different from the rest [verified: primary source, S9, 2021-10-19].
- 2.5 dimensions. Animations are not 3-D. Tilt shows a flat surface and no depth behind it [verified: primary source, S9].
- Authentically digital. The phrase is the usual shorthand in design write-ups for "no skeuomorphism: no gloss, textures or fake materials". We did not find it in a fetched Microsoft page, so treat the wording as community lore [community claim, S16] and the content as supported by S9 (no textures, lighting or extrusions).
- Tone. Friendly and light, no jargon or hex error codes [verified: primary source via blog, S12, 2014-03].
- Discreet color. High-contrast, restrained, with the user's accent as the single loud color. Use loud colors sparingly, default to neutral or monochrome [verified: primary source, S4, 2021-10-19].

### 1.2 Windows Phone 7, 8, 8.1 and Windows 10 Mobile

| Generation | What changed for design | Source |
|---|---|---|
| WP7 / 7.5 (2010-2011) | Panorama and Pivot, Application Bar with circled icons, live tiles from 7.5 (Mango). | [community claim, S15, 2011-12-20] |
| WP8 (2012) | 20 accent colors (WP7 had fewer), small, medium and wide tiles, flip, iconic and cycle tile templates. WP8 themes also reach 7.8 devices. | [verified: primary source, S3, S8, 2021-10-19] |
| WP8.1 (2014) | WinRT XAML apps: Hub replaces Panorama, new Pivot, CommandBar replaces ApplicationBar, MessageDialog, jump lists via SemanticZoom. | [inference]: the WinRT controls exist in the current docs (S19, S26) and the WP8 controls are the archived ones (S5, S6, S7). No WP8.1-era design guide was fetched. |
| Windows 10 Mobile (2015) | "Microsoft Design Language 2": thinner borders, hamburger menus, SplitView, ContentDialog, Segoe UI instead of Segoe WP, Segoe MDL2 Assets for icons. | [community claim, S16] for the 2015 summary; the controls themselves in S19, S20, S25. |
| After 2017 | Fluent Design gradually replaced Metro. | [community claim, S16] |

The practical split for a Flutter library: a "classic" look (WP7/8/8.1: lowercase pivot headers, huge light titles, circled app bar icons, turnstile transitions, tilt) and a "W10M" look (hamburger, Segoe UI, flatter app bar with labels beside icons, content dialogs). The phones in this project are a 920 on W10M and a 1020 on WP8.1, so both matter. Build the classic look first, since it is the identifiable Windows Phone, and add W10M variants as theme flags ([inference]).

## 2. Typography

### 2.1 Fonts

WP8 apps use Segoe WP in four weights: Normal ("Segoe WP"), Light, Semilight and Semibold [verified: primary source, S2, 2021-10-19]. Segoe WP differs from Segoe UI mainly in its numerals [community claim, S16]. Windows 10 apps switched to Segoe UI [community claim, S16; current guidance in S18, 2026-07-14].

### 2.2 The WP8 size ramp

These are the PhoneFontSize resources. WP8 sizes are in pixels at the 480x800 base. They are fractional because they come from points: 18.667 px is 14 pt, 20 is 15 pt, 22.667 is 17 pt, 25.333 is 19 pt, 32 is 24 pt, 42.667 is 32 pt, 72 is 54 pt, 186.667 is 140 pt (px = pt x 4/3) [inference, arithmetic on S2].

| Resource | Size (px) | Typical use |
|---|---|---|
| FontSizeSmall | 18.667 | captions, subtle text |
| FontSizeNormal | 20 | body text (Minimum font size guidance is 15 pt, S12) |
| FontSizeMedium | 22.667 | Title3 |
| FontSizeMediumLarge | 25.333 | |
| FontSizeLarge | 32 | Title2, group headers |
| FontSizeExtraLarge | 42.667 | |
| FontSizeExtraExtraLarge | 72 | Title1, page title |
| FontSizeHuge | 186.667 | Huge style, used with Light weight |

Sizes: [verified: primary source, S2, 2021-10-19].

### 2.3 The text styles

Taken from the theme resources page [verified: primary source, S2, 2021-10-19]:

| Style | Family | Size | Color |
|---|---|---|---|
| Normal | Segoe WP | Normal (20) | Foreground |
| Subtle | Segoe WP | Normal (20) | Subtle |
| Small | Segoe WP | Small (18.667) | Subtle |
| Title3 | Semilight | Medium (22.667) | Foreground |
| Title2 / Large | Semilight | Large (32) | Foreground |
| ExtraLarge | Semilight | ExtraLarge (42.667) | Foreground |
| Title1 | Semilight | ExtraExtraLarge (72) | Foreground |
| GroupHeader | Semilight | Large (32) | Subtle |
| Accent | Semibold | Normal (20) | Accent |
| Contrast | Semibold | Normal (20) | Contrast foreground |
| Huge | Light | Huge (186.667) | Foreground |

All text styles carry a 12 px horizontal margin (PhoneHorizontalMargin) [verified: primary source, S2].

Line heights are not given in the archived pages. Segoe WP's own metrics give one: the hhea ascender 2210 plus descender 514 over 2048 units per em is 1.33 [verified: primary source, S40, 2015-02-06]. That Silverlight lays lines out at the font's height is [inference]. The same files give the faces' OS/2 weight classes: Light 300, Semilight 350, Regular 400, Semibold 600, Bold 700, Black 800 [verified: primary source, S40]. Flutter has no w350, so which weight picks Semilight on the phone is still a test to run [inference].

### 2.4 Page title, app title, pivot header, panorama title

The WP8 page template shows a small uppercase application title above a large lowercase page title. Two source facts: titles are lowercase, except section titles, which are uppercase [verified: primary source via blog, S12, 2014-03], and App Bar menu items are lowercased automatically [verified: primary source, S7, 2021-10-19]. The page template's margins are in Visual Studio 2015's WP8 project templates: a title panel with the margin 12,17,0,28; the application title in PhoneTextNormalStyle (so 12 px side margins); the page title in PhoneTextTitle1Style with the margin 9,-7,0,0; and a content panel with the margin 12,0,12,0 [verified: primary source, S38, 2015-07-06]. The data-bound template's list items put a PhoneTextExtraLargeStyle title over a PhoneTextSubtleStyle line with the margin 12,-6,12,0, leave 17 under each item, and give the list the margin 0,0,-12,0 [verified: primary source, S38, DataboundApp MainPage.xaml:44-57]. The pivot header is a fixed height that apps cannot change, and header text should be one or two words [verified: primary source, S5, 2021-10-19].

WP8 Silverlight values from the theme files (S31, SDK 8.0, 2013-01-01) [verified: primary source]:

| Item | Value |
|---|---|
| Pivot header font size (PivotHeaderFontSize) | 72 (54 pt) |
| Pivot title (app name) | Semibold, 22.667 (PivotTitleStyle) |
| Pivot item margin | 12,28,12,0 |
| Unselected pivot header opacity | 0.4 in the dark theme, 0.23144 in the light theme (PhonePivotUnselectedItemOpacity) |
| Panorama section header | SemiLight, 66 (50 pt), character spacing -35 |
| Long list group header (text) | SemiLight, 29.333 (22 pt), accent color |
| Long list group header letter tile | SemiLight, 42.667 (32 pt) |
| Jump list strings | Semibold, 26.667 (20 pt) |
| Jump list alphabet (small, for non-Latin) | Bold, 37.333 (28 pt) |
| Jump list alphabet | Semibold, 48 (36 pt) |
| Empty list header | SemiLight, 32 (24 pt), 60 percent foreground |
| Font families | Segoe WP, Segoe WP Light, Segoe WP SemiLight, Segoe WP Semibold, Segoe WP Bold |

WP8 Panorama and Pivot templates, from Microsoft.Phone.dll (S37, 2012-09-26) [verified: primary source]:

| Item | Value |
|---|---|
| Panorama layout | a Grid with rows Auto and *: the title row is as tall as the title, the sections fill the rest (generic.xaml:120-123) |
| Panorama title | PhoneFontFamilyLight, 170, character spacing -35, margin 10,-34,0,0 (generic.xaml:129-131) |
| Panorama item | Grid margin 12,0,0,0 (generic.xaml:150); content margin is the item's Padding, 0 by default |
| Panorama item header | SemiLight, 66, character spacing -35, margin 12,-2,0,38 inside the item's margin (generic.xaml:155) |
| Pivot title | margin 24,17,0,-7 (generic.xaml:279) |
| Pivot header item | padding 21,0,1,0, so the first header starts at 21 and two headers are 22 apart; headers sit in a Canvas (generic.xaml:192, 242) |

The unfocused pivot headers are drawn dimmed (the 0.4 opacity is from S31), so the next header peeks in from the right edge [inference for the peek].

WP8.1 WinRT values (S33 and S34, Windows Phone 8.1 SDK, 2015-02-03; multiply by 1.25 for WP8 pixels, see the note under the source list) [verified: primary source]:

| Item | Value |
|---|---|
| Pivot header | SemiLight, 57, character spacing -25, padding 0,0,0,6.5, margin 16,-6.5,0,0 |
| Pivot header unselected color | PhoneControlDisabled: #66FFFFFF dark, #66000000 light |
| Pivot title (app name) | Normal family, SemiBold, 18.14, margin 19,38,0,0 portrait or 19,25,0,0 landscape |
| Pivot item margin | 19,22.5,19,0 |
| Pivot header slide transition | 0.33 s between Unselected and UnselectedLocked, locked offset 40 (PhonePivotLockedTranslation) |
| Pivot snap | MandatorySingle, centered |
| Hub header | Light, 78, character spacing -22, margin 15,1,0,0 |
| Hub section header | SemiBold, 19, character spacing -10, margin -1,5,0,31.5 |
| Hub section margin | 19,0,0,0 |
| Hub internals | ItemsStackPanel with CacheLength 6; three transforms for background, wrap background and header parallax; background fades with FadeIn and FadeOut theme animations |

Section 2.5 has the rest of the WP8.1 type styles. The Panorama title is the "large app title": a huge Light-weight string that moves slower than the content and slower than the background [verified: primary source, S6, 2021-10-19]. Its size is 170 in the Panorama template, not the Huge resource's 186.667 [verified: primary source, S37, generic.xaml:131]. Section 5.2 gives the layer order the other way round, with the background slowest, also citing S6; section 10 keeps the question open. Section titles are larger than their content [verified: primary source via blog, S12].

### 2.5 WP8.1 and Windows 10 type ramps

WP8.1 WinRT XAML kept the WP8 resource names (PhoneFontFamilyNormal is Segoe WP, with Light, SemiLight and SemiBold variants) but added a new ramp in smaller numbers. Base text style: Segoe WP, size 18.14, wrap whole words, line height 21.5, optical margin alignment trim side bearings [verified: primary source, S33 and S34, Windows Phone 8.1 SDK, 2015-02-03].

| Resource | Size |
|---|---|
| TextStyleSmallFontSize | 10.66 |
| TextStyleMediumFontSize | 16 |
| TextStyleLargeFontSize | 18.14 |
| TextStyleExtraLargeFontSize | 25.5 |
| TextStyleExtraLargePlusFontSize | 29.86 |
| TextStyleExtraExtraLargeFontSize | 34.14 |
| ContentControlFontSize | 20.26 |
| ControlContentThemeFontSize | 12 |

[verified: primary source, S33]

| Style | Family and weight | Size | Line height | Other |
|---|---|---|---|---|
| BaseTextBlockStyle | Segoe WP | 18.14 | 21.5 | foreground PhoneForeground |
| BodyTextBlockStyle | Segoe WP | 18.14 | 24 | |
| TitleTextBlockStyle | Segoe WP, SemiBold | 18.14 | 21.5 | no wrap |
| HeaderTextBlockStyle | SemiLight | 57.5 | 57.5 | no wrap |
| SubheaderTextBlockStyle | SemiLight | 30 | 33 | |
| GroupHeaderTextBlockStyle | SemiLight | 23.73 | 23 | mid brush, character spacing -3 |
| ListViewItemTextBlockStyle | SemiLight | 29.86 | 33.5 | no wrap |
| ListViewItemSubheaderTextBlockStyle | SemiLight | 16 | 20 | mid brush, no wrap |
| ListViewItemContentTextBlockStyle | Segoe WP | 16 | 20 | foreground brush |
| ControlHeaderTextBlockStyle | Segoe WP | 16 | 17.5 | mid brush |
| MessageDialogTitleStyle | Segoe WP, SemiBold | 25.5 | 31.5 | character spacing 3 |
| MessageDialogContentStyle | Segoe WP | 18.14 | 21.5 | |
| FlyoutPickerTitleTextBlockStyle | Segoe WP, SemiBold | 18.14 | | character spacing 15 |
| FlyoutPickerListViewItemContentPresenterStyle | SemiLight | 25.5 | | |
| Button text | SemiBold (PhoneButtonFontWeight) | | | min size 109 x 57.5, content padding 9.5,0,9.5,3.5 |

[verified: primary source, S33 and S34]

Windows 10 SDK 10586 (S35, S36; shared UWP dictionary, nothing in it is phone-only). Base style: XamlAutoFontFamily, SemiBold, size 15, wrap, line stacking MaxHeight [verified: primary source, S35, Windows 10 SDK 10586, 2015-11].

| Style | Weight | Size |
|---|---|---|
| HeaderTextBlockStyle | Light | 46 |
| SubheaderTextBlockStyle | Light | 34 |
| TitleTextBlockStyle | SemiLight | 24 |
| SubtitleTextBlockStyle | Normal | 20 |
| BodyTextBlockStyle | Normal | 15 |
| CaptionTextBlockStyle | Normal | 12 |
| ControlContentThemeFontSize, ContentControlFontSize | | 15 |
| PivotHeaderItemFontSize | SemiLight | 24 (character spacing -25) |
| PivotTitleFontSize | Bold | 15 |
| HubHeaderThemeFontSize | Light | 34 |
| HubSectionHeaderThemeFontSize | Normal | 20 |
| ListViewHeaderItemThemeFontSize | | 20 |
| SettingsFlyoutHeaderThemeFontSize | | 26.667 |

XamlAutoFontFamily resolves per script at runtime, Segoe UI for Latin text; the file does not say that, so treat it as [inference]. The same file still defines PhoneFontFamilyNormal as Segoe WP [verified: primary source, S35].

The current Windows ramp (Segoe UI Variable, 14/20 body, 20/28 subtitle, 28/36 title, 40/52 title large, 68/92 display, 12/16 caption) is a desktop-era ramp [verified: primary source, S18, 2026-07-14]. Minimum guidance today is 14 px semibold or 12 px regular [verified: primary source, S18].

## 3. Color and theme

### 3.1 Two backgrounds, one accent

A theme is a background (dark or light) plus an accent. Only colors change with the theme; fonts and sizes do not [verified: primary source, S3, S4, 2021-10-19]. The default is a dark background with the blue (cyan) accent. Operators and OEMs may add one extra accent color, so code must not assume the list is closed [verified: primary source, S4].

Pure black and pure white are the dark and light backgrounds, confirmed by the theme files below. The values come from the WP8 SDK Design folder (S31) and the WP8.1 WinRT dictionaries (S33) [verified: primary source].

WP8 Silverlight theme colors (S31, SDK 8.0, file dated 2013-01-01; S32 has the same values). Alpha is written as in the file (AARRGGBB):

| Resource | Dark | Light |
|---|---|---|
| PhoneBackgroundColor | #FF000000 | #FFFFFFFF |
| PhoneForegroundColor | #FFFFFFFF | #DE000000 (87 percent black) |
| PhoneContrastBackgroundColor | #FFFFFFFF | #DE000000 |
| PhoneContrastForegroundColor | #FF000000 | #FFFFFFFF |
| PhoneChromeColor (status and app bar) | #FF1F1F1F | #FFDDDDDD |
| PhoneSubtleColor | #99FFFFFF (60 percent) | #66000000 (40 percent) |
| PhoneDisabledColor | #66FFFFFF (40 percent) | #4D000000 (30 percent) |
| PhoneSemitransparentColor | #AA000000 | #AAFFFFFF |
| PhoneProgressBarBackgroundColor | #19FFFFFF | #19000000 |
| PhoneTextHighContrastColor | #FFFFFFFF | #DE000000 |
| PhoneTextMidContrastColor | #99FFFFFF | #73000000 |
| PhoneTextLowContrastColor | #73FFFFFF | #40000000 |
| PhoneTextBoxColor (idle fill) | #BFFFFFFF | #26000000 |
| PhoneTextBoxEditBackgroundColor | #FFFFFFFF | #00000000 |
| PhoneTextBoxForegroundColor | #FF000000 | #DE000000 |
| PhoneTextBoxReadOnlyColor | #77000000 | #2E000000 |
| PhoneTextCaretColor | #FF000000 | #DE000000 |
| PhoneButtonBasePressedForegroundColor | #FFFFFFFF | #FFFFFFFF |
| PhoneInactiveColor (deprecated) | #33FFFFFF | #33000000 |

`winphone_ui` draws light-theme subtle text at #99000000 (60 percent) instead of PhoneSubtleColor's #66000000. On white, #66000000 comes out about 2.8:1 and #99000000 about 5.7:1 by the WCAG contrast formula, and WCAG asks 4.5:1 of body text. This is a contrast decision of the package, not a source value; the dark value stays S31's.

The accent is not in these files; it comes from the user's choice and is one of the 20 files in `AccentColors\`. PhoneTextBoxEditBorderBrush, PhoneRadioCheckBoxPressedBrush and the pressed button background use the accent. The check box and radio outline and check brushes use the foreground color, and their fill is transparent. Border and stroke thickness are 3 (S31).

WP8.1 WinRT theme colors (S33, Windows Phone 8.1 SDK, file dated 2015-02-03; "Default" is the dark theme):

| Resource | Dark | Light |
|---|---|---|
| PhoneBackgroundColor, PhonePageBackgroundColor | #FF000000 | #FFFFFFFF |
| PhoneForegroundColor | #FFFFFFFF | #FF000000 (full black, not 87 percent) |
| PhoneChromeColor | #FF1F1F1F | #FFDDDDDD |
| PhoneDisabledColor, PhoneControlDisabledColor | #66FFFFFF | #66000000 |
| PhoneTextHighColor | #FFFFFFFF | #DE000000 |
| PhoneTextMidColor | #99FFFFFF | #73000000 |
| PhoneTextLowColor | #73FFFFFF | #40000000 |
| PhoneTextOverAccentColor | #FFFFFFFF | #FFFFFFFF |
| PhoneBaseMediumHighColor | #CCFFFFFF | #BF000000 |
| PhoneBaseMidColor | #99FFFFFF | #73000000 |
| PhoneBaseMediumMidColor | #80FFFFFF | #80000000 |
| PhoneBaseLowColor | #73FFFFFF | #40000000 |
| PhoneBaseMediumMidSolidColor | #FF666666 | #FFCCCCCC |
| PhoneBaseLowSolidColor | #FF747474 | #FFBFBFBF |
| PhoneImagePlaceholderColor | #FF3D3D3D | #FFCCCCCC |
| TextBoxBackgroundColor and TextBoxBorderColor | #FFFFFFFF | #FFBFBFBF |
| TextBoxForegroundColor | #FF000000 | #FF000000 |
| TextBoxPlaceholderColor | #FF909090 | #40000000 |
| ContentDialogDimmingColor | #99000000 | #99FFFFFF |
| ProgressBar track | accent at 0.16 opacity | accent at 0.16 opacity |

Mapped brushes in S33: the command bar background is PhoneChrome and its foreground is PhoneTextHigh; the content dialog and flyout background is PhoneChrome; the menu flyout background is PhoneBackground with a PhoneForeground border; the app bar background is the page background; the pressed state of a button, check box and combo box fills with the accent and puts PhoneTextOverAccent on top; the disabled state uses PhoneBaseLow. The WinRT text brushes are Foreground (full), Mid (60 percent dark, 45 percent light) and Low (45 percent dark, 25 percent light), which replace the WP8 Subtle brush. The light-theme foreground is #FF000000 in WP8.1 against #DE000000 in WP8 [verified: primary source, S31, S33].

The Windows 10 SDK 10586 dictionary (S35, 2015-11) defines the same idea with System names. Dark: SystemAltHigh #FF000000, SystemBaseHigh #FFFFFFFF, SystemBaseMediumHigh #CCFFFFFF, SystemBaseMedium #99FFFFFF, SystemBaseMediumLow #66FFFFFF, SystemBaseLow #33FFFFFF, SystemChromeMedium #FF1F1F1F, SystemChromeLow #FF171717, SystemChromeMediumLow #FF2B2B2B, SystemListLow #19FFFFFF, SystemListMedium #33FFFFFF. Light: SystemAltHigh #FFFFFFFF, SystemBaseHigh #FF000000, SystemBaseMedium #99000000, SystemBaseMediumLow #66000000, SystemBaseLow #33000000, SystemChromeMedium #FFE6E6E6, SystemChromeLow #FFF2F2F2 [verified: primary source, S35]. The accent is resolved at runtime and is not in the file.

### 3.2 The 20 accent colors

[verified: primary source, S31, `AccentColors\*.xaml`, SDK 8.0, 2013-01-01]. All 20 hex values below were read from the 20 SDK files (PhoneAccentColor in each) and match the community list S13 exactly, so the table is now confirmed. The WP8.1 SDK (S32) ships the same 20 file names.

| Name | Hex | Name | Hex |
|---|---|---|---|
| Lime | #A4C400 | Magenta | #D80073 |
| Green | #60A917 | Crimson | #A20025 |
| Emerald | #008A00 | Red | #E51400 |
| Teal | #00ABA9 | Orange | #FA6800 |
| Cyan (listed as "Blue (Cyan)" in S3's screenshot caption) | #1BA1E2 | Amber | #F0A30A |
| Cobalt | #0050EF | Yellow | #E3C800 |
| Indigo | #6A00FF | Brown | #825A2C |
| Violet | #AA00FF | Olive | #6D8764 |
| Pink | #F472D0 | Steel | #647687 |
| Mauve | #76608A | Taupe | #87794E |

One caveat from a search snippet of an MSDN sample: WP 7.1 changed lime to #A2C139 and magenta to #D80073 [community claim, https://learn.microsoft.com/en-us/archive/blogs/jerrynixon/mango-sample-resources-part-2-colors, date not read]. The values above are the WP8 ones. A WP7 mode would need the older list.

### 3.3 How the accent is used

The accent singles out items of interest (PhoneAccentBrush) [verified: primary source, S2]. It colors live tile backgrounds when the tile image is transparent, the active pivot header and links, checked toggles, progress bars and the system chrome highlights [inference from S2, S3, S8]. Guidance for lists is the reverse of Material: no selected-state backgrounds in lists, and no background fills; put the accent on text foreground instead [verified: primary source via blog, S12, 2014-03].

### 3.4 Brush names to mirror in the theme class

The full brush set to model as `ThemeData` fields [verified: primary source, S2, 2021-10-19]: Accent, Foreground, Background, ContrastBackground, ContrastForeground, Disabled, Subtle, Transparent, Semitransparent, Chrome. Plus TextBox (Box, Caret, Foreground, EditBackground, EditBorder, ReadOnly, SelectionForeground) and RadioButton/CheckBox (Box, Disabled, Check, CheckDisabled, Pressed, PressedBorder).

### 3.5 System tray and app bar colors

PhoneChromeColor is "the color of the status bar and application bar" [verified: primary source, S2]. The app bar background and foreground are settable, but Microsoft advises the system theme colors, because custom colors affect icon quality, menu animation and even power use on some display types [verified: primary source, S7, 2021-10-19]. Opacity is meant to be 0, 0.5 or 1: at 1.0 the page shrinks to make room, below that the bar overlays the page [verified: primary source, S7]. The chrome tints are #1F1F1F in the dark theme and #DDDDDD in the light theme [verified: primary source, S31 and S33, SDK 8.0 and 8.1]. The WinRT command bar uses the same chrome color for its background (S33).

## 4. Layout

- Page margin: 12 px or 24 px on the left. Titles, headers and content align to the same margin, and right edges use the same 12 or 24 [verified: primary source via blog, S12, 2014-03].
- Spacing: a multiple or subdivision of 12 px between elements [verified: primary source via blog, S12]. The debug overlay is 25 x 25 squares inside a 24 px padding, offset by 12 px, which one commenter queried as possibly 24 [community claim, S12 comments, 2014-05]. Use a 12 px unit.
- Theme thickness resources: PhoneMargin 12, PhoneHorizontalMargin 12,0, PhoneVerticalMargin 0,12, PhoneTouchTargetOverhang 12, PhoneTouchTargetLargeOverhang 12,20, PhoneBorderThickness 3, PhoneStrokeThickness 3 [verified: primary source, S2].
- Bottom padding: add 95 px of space under scrollable content, so it clears the bottom edge and app bar. Rubber-band at the end of the list returns content to the edge [community claim, S12, 2014-03]. No SDK file, template or Toolkit file read on 2026-12-11 has the 95.
- Resolution base: WP8 targets WXGA (768x1280), WVGA (480x800) and 720p (720x1280); Microsoft recommends shipping WXGA assets and letting them scale [verified: primary source via blog, S12]. Layout is in the 480-wide view-pixel space: every Windows Phone Silverlight screen is 480 view pixels wide [verified: primary source, S45, 2021-10-19]. A 480 px wide design therefore maps to Flutter logical pixels one to one when the app lays out 480 wide ([inference]). The 920 is 768x1280 and the 1020 is 768x1280 (see [01-native-toolchain-and-devices.md](01-native-toolchain-and-devices.md)); both are 480 logical wide at 1.6x scale.
- W10M uses effective pixels and a multiple-of-4 rule [verified: primary source, S29, 2026-07-14]. Keep 12 as the Metro unit; 12 is a multiple of 4, so the two do not conflict.
- App bar: 72 px tall in portrait (a 72 px wide column in landscape, where it moves to the side). The height is fixed [verified: primary source, S7, 2021-10-19].

### Touch targets

Recommended 9 mm, minimum 7 mm, minimum gap 2 mm, visual size 60-100 percent of the target, minimum font size 15 pt [verified: primary source via blog, S12, 2014-03]. In px on the 920 (about 332 ppi) that is roughly 116 px recommended, 91 px minimum, 26 px gap [inference, arithmetic]. In Flutter logical pixels at 1.6x scale that is about 72, 57 and 16. Expose these as `WpTouchTarget` constants in mm converted through the device's physical size, with the logical px values as a fallback ([inference]).

## 5. Signature controls and patterns

### 5.1 Pivot

A horizontal strip of pages with a header row of labels. Flick or pan horizontally changes page. Pages are cyclic: swiping past the last page goes to the first [verified: primary source, S5, 2021-10-19].

Rules to encode as asserts or docs: at most four pages; one or two words per header; headers fixed height; never nest a Pivot in a Pivot or a Panorama; no sliders, toggles, maps or other pan-capable controls inside; no edit controls; keep empty pages with a placeholder [verified: primary source, S5; S12].

### 5.2 Panorama and the W8.1 Hub

A full-screen horizontal canvas with layered parallax: background image (slowest), huge title, section titles, then the sections which move at finger speed. Wraps around from last to first. Portrait only. At most five sections. Use a minimized app bar. Backgrounds are 480x800 to 1024x800 px, dark, soft and low-contrast, optionally under a semi-transparent black overlay. Section titles animate off on navigation. The last-visited section is restored on return [verified: primary source, S6, 2021-10-19]. Vertical scroll inside a section is fine if there is no horizontal scroll in parallel [verified: primary source, S6]. The control should not be the whole app [community claim, S12, 2014-03]. In WP8.1 the Hub is the Panorama's successor; we infer that it keeps these layers but drops wraparound [inference, no fetched WP8.1 page]. The WP8.1 Hub template argues the other way: it has a separate "wrap background" transform (section 2.4, S34), which suggests the hub does wrap. Section 10 keeps this open, as it does the layer order, which section 2.4 quotes from S6 with the title slower than the background.

### 5.3 Live tiles and the Start screen

Three sizes: small, medium, and wide (optional). All tiles start medium. The user can resize at any time, and the app must let the user turn tile updates off [verified: primary source, S8, 2021-10-19]. WP8 has three tile templates: flip, iconic and cycle. Tiles should not have rounded corners or 3-D elements and should avoid pure black or white backgrounds. The entire tile is one click target. Use absolute times, not "two hours ago" [verified: primary source, S8; S12].

Pixel sizes: flip and cycle tiles are 159 x 159 small, 336 x 336 medium and 691 x 336 wide; iconic tiles are 110 x 110 small and 202 x 202 medium [verified: primary source, S46, 2021-10-19]. That these are WXGA pixels, scaled down on other screens, is from memory [inference]. The Start screen is a vertical scroll of a two-column grid (three on some W10M devices) of these tiles, with an arrow button to the all-apps list [inference]. Tile design is a Start-screen shell feature. A Flutter app cannot create live tiles without a native bridge, so the library should only offer a `WpTile` widget for in-app grids ([inference]).

### 5.4 The Application Bar

A row of icon buttons plus an ellipsis along the bottom. Tapping the ellipsis shows the icon labels and the text menu items, with a slide-up animation. Menu items are lowercased automatically, not hierarchical, ideally 14-20 characters and no more than five. Mode is Default (large) or Minimized, which is the small ellipsis-only bar for panoramas. Landscape: the bar moves to the side and is always full size [verified: primary source, S7, 2021-10-19]. Place common actions (refresh, search, settings) here; avoid floating buttons and in-page buttons except in dialogs, panoramas and quick actions [verified: primary source via blog, S12].

The circled-icon rule: icons in a circle are actions; icons without a circle are indications [verified: primary source via blog, S12, 2014-03]. A bar holds one to four icon buttons [verified: primary source, S44, 2021-10-19]. Each icon is 48 x 48 with its glyph inside the central 26 x 26 [verified: primary source, S43, 2021-10-19]. The SDK's basecircle.png draws the circle with a stroke of about 3 px [inference, read off S39]. The SDK 8.0 button template is not in the theme files (the ApplicationBar is a native shell control), so the time the bar takes to expand has no source yet.

### 5.5 CommandBar (WP8.1 and W10M)

The CommandBar is the successor. Closed modes: Compact (icons and the "see more" button), Minimal (a thin bar that opens on touch) and Hidden. Opening shows labels and the overflow menu, which opens upward by default. On a 320 epx wide screen at most four primary commands fit. Icons are 20 px in the bar and 16 px in the overflow. Phones should put it at the bottom. Labels can sit below or to the right of icons [verified: primary source, S19, 2026-10-14]. Accept goes left of cancel [verified: primary source, S19].

Numbers from the SDK files [verified: primary source]:

| Item | WP8.1 (S33, S34, 2015-02-03) | Windows 10 SDK 10586 (S35, S36) |
|---|---|---|
| Bar height | CommandBar MaxHeight 57.5, AppBarThemeMinHeight 54.5 | AppBarThemeMinHeight 60, compact 48, minimal 24 |
| Background and foreground | PhoneChrome and PhoneTextHigh | not read |
| Border | top border 1.5 (AppBarBottomBorderThemeThickness 0,1.5,0,0) | 0 |
| AppBarButton width | 80 full size, 48 in the Compact state (portrait), label hidden in Compact | not read |
| Button circle | ellipse 38.5 x 38.5, stroke 2.5, margin 0,12,0,4 | not read |
| Button label | 9.5, centered, width 70.5, bottom margin 10.5 | not read |
| Pressed state | circle fills with the foreground brush, glyph takes the pressed foreground (PhoneBackground) | not read |
| Primary and secondary items | primary on the right, secondary on the left, in two ItemsControls | not read |
| Expand ("see more") button | not found | 48 x 24, circle diameter 3 |
| Overflow menu | not found | min width 160 (240 touch), max width 480, max height 198 |

The WP8.1 icon button is a stroked circle that fills on press and has no tilt. The tilt belongs to list items (section 5.12) [verified: primary source, S34].

### 5.6 Lists, jump lists and semantic zoom

List items use tilt on press and never a selected state, except in pickers [verified: primary source via blog, S12]. Hierarchy comes from size and color of text. Grouped lists show a sticky group header (a colored tile with the letter on WP7/8). Tapping a header opens the jump list, a grid of letters where letters without items are disabled. This is the "Long List Selector" of the WP Toolkit and the SemanticZoom of WinRT [inference: the jump list look is from memory, the behavior from S26]. The jump list colors in WP8.1 are verified: an enabled letter tile uses the accent as background and PhoneTextOverAccent as text, a disabled one uses #FF1F1F1F background and #FFFFFFFF text in the dark theme [verified: primary source, S33 JumpListDefault* brushes, 2015-02-03]. Font sizes for the jump list and group headers are in section 2.4.

List item template facts [verified: primary source, S34, 2015-02-03]: a ListViewItem has no pressed color change, only a PointerDownThemeAnimation on its content container and a PointerUpThemeAnimation on return; disabled items fade to opacity 0.4; items have margin 0; the multi-select check box slides in by 40.5 over 0.15 s (ListViewItemContentOffsetX, transition GeneratedDuration 0:0:0.15) and the content shifts right by 25.5; selection draws a 3 thick border with a corner earmark 34 x 34 and a check glyph. The numbers behind PointerDownThemeAnimation (scale, duration, easing) are not in the XAML; they live in the system runtime. Windows 10 SDK 10586 uses disabled opacity 0.55, selected border thickness 4, minimum item size 88 x 44, and a reorder hint offset of 10 (S35).

SemanticZoom: zoomed-in view is the items, zoomed-out view is the group headers. Tapping a header toggles views; pinch can be enabled. Keep the zoomed-out view to three screens or fewer, and keep layout and pan direction the same in both views [verified: primary source, S26, 2026-12-08].

### 5.7 Toggle switch

WP8 shows a labeled horizontal switch: a header, the word On or Off, and a track with a square thumb. The WP8 ToggleSwitch is the Toolkit's, in WP8 pixels [verified: primary source, S41, Toolkit.WP8 Themes/Generic.xaml]:

| Part | Value |
|---|---|
| Control | Segoe WP Light, Large (32); Grid margin 12,5,12,42 (Generic.xaml:237, 271) |
| Header | Normal (20), PhoneSubtleBrush, margin -1,0,0,0 |
| On or Off text | margin -1,1,0,-7 (Generic.xaml:299) |
| Switch | a 136 x 95 button with the margin -22,-29,-24,-28, bottom aligned, across both rows (Generic.xaml:192, 307) |
| Track | 89 wide (Generic.xaml:193), 34 high, accent fill, a 3 foreground border with a 4 background border inside it |
| Cover | a 77 x 20 background bar over the accent, centered, moved 0 to 69 |
| Thumb | 28 x 38 with 4 px background strips at its sides (margin -4,0), so 20 x 38 visible in the foreground color, left aligned (Generic.xaml:215-216) |
| Motion | thumb and cover move to 69 in 0.05 s with an ExponentialEase, Exponent 15, EaseOut (Generic.xaml:150-170) |
| Disabled | the track fill takes the foreground brush; the switch at 0.3 opacity, header and text at 0.3 |

The WP8.1 template has the same layout in WinRT units (multiply by 1.25 for WP8 pixels) [verified: primary source, S34, 2015-02-03]:

| Part | Value |
|---|---|
| Layout | header on top (Normal 16, mid brush), On or Off text below it (Normal 25.5), switch at the right in a 77 wide column, 13.5 gap |
| Control padding | 0,0,25.5,0 |
| Switch bounds | height 36, outer border 2.5 thick with margin 3,4.5,3,4.5, inner border 2.5 |
| Thumb | rectangle 20.5 wide, stroke 2.5, fill PhoneForeground, stroke PhoneBackground |
| Track fill ("curtain") | rectangle 64 wide, accent color when on, slid out to X = -64 when off |
| Thumb travel | X = 56.5 when on, 0 when off |
| Drag margin | the touch Thumb extends -13.5 left and right, -15.5 up, -6.5 down |
| Motion | RepositionThemeAnimation on the thumb and the curtain, no explicit duration |
| Disabled | thumb PhoneBaseMediumMidSolid, track the same, outer border PhoneBaseLow |

Windows 10 SDK 10586 sets MinWidth 154 and the on-state stroke to 0 in the default theme (S36, S35). Windows guidance now: use it for binary settings that take effect immediately, label with one or two words, and use the default On/Off labels [verified: primary source, S27, 2026-09-21]. Not allowed inside Pivot or Panorama (they conflict with horizontal swipes) [verified: primary source, S5, S12].

### 5.8 Check box and radio

Both use the PhoneRadioCheckBox brush family with pressed, disabled and check brushes [verified: primary source, S2, 2021-10-19]. They are square (check box) and round (radio) outlines with a 3 px border (PhoneBorderThickness) and fill on press [verified: primary source, S31, SDK 8.0, 2013-01-01]. WP8 sizes from S31: the check box is a 32 x 32 square with a 3 border and a 23 x 21 check path; its indeterminate mark is 16 x 16; the radio is a 32 circle with a 16 x 16 dot; both sit in a 12,20 touch margin and use a 32 px first column; pressed fills the box with the accent and draws the mark in white; disabled uses the disabled brush. Content text is Normal at 22.667, 12 px right of the box (content margin 12,0,0,0; S31, System.Windows.xaml:304). The WP8 text box is MediumLarge (25.333) text inside a 3 px border, with a padding of 2 plus PhoneTextBoxInnerMargin 1,2 between them, and the touch overhang of 12 on every side around it (S31, System.Windows.xaml:510-592, ThemeResources.xaml:183, 194, 198). The WP8 button is a 3 px foreground border, transparent fill, Semibold 22.667, padding 10,5,10,6, zero corner radius, and it fills with the accent on press (S31). WP8.1 WinRT: border thickness 2.5 (check box 2.5, button 1.5), button minimum 109 x 57.5, text padding next to the box 8,0,0,0, check box and radio minimum width 168, touch overhang 0,16 (S33). Pressed fill is the accent in both generations. Tilt applies to them [verified: primary source, S11, 2021-10-19]. Use toggles for immediate settings, check boxes for optional items and multi-select [verified: primary source, S27].

### 5.9 Progress

Two ProgressBar looks: a solid bar that fills left to right, and a series of equal, evenly spaced blocks that appear from left to right [verified: primary source, S10, 2021-10-19]. The famous "dots" are the indeterminate bar: five small dots that stream across the top of the screen. It lives in the system tray area in WP8 apps [community claim, S12, 2014-03]. Labels: gerund while moving ("Downloading"), past participle when stopped ("Download failed"), lowercase in built-in apps [verified: primary source, S10]. The dot count, size and timing are now in the SDK files [verified: primary source].

WP8 Silverlight ProgressBar (S31, 2013-01-01): the determinate bar is a 4 high track in the 10 percent foreground color with a 4 high accent indicator, padded 12 left and right. The indeterminate bar is five 4 x 4 accent squares (Slider0 to Slider4) with bitmap cache. The animation itself runs in code inside Microsoft.Phone.dll, not in the XAML, so the WP8 timing is not here.

WP8.1 WinRT ProgressBar (S34, 2015-02-03). Five squares E1 to E5, each 3.5 x 3.5, bar min height 3.5, track is the accent at 0.16 opacity. Indeterminate storyboard repeats forever:

| Part | Value |
|---|---|
| Container sweep | EllipseGrid translates from the start to the end position over 3.917 s |
| Per dot motion | 4 keyframes: start at 0, ease to the "well" position (the middle) at 1 s, hold until 2 s, ease out to the end at 3 s |
| Dot easing | spline 0.4,0,0.6,1 on the two moves; exponential ease (exponent 16) keyframes at the start (EaseOut) and at 2 s (EaseIn) |
| Stagger | dot n starts 0.167 s after dot n-1: 0, 0.167, 0.333, 0.5, 0.667 s |
| Dot visibility | opacity 1 from its start offset until offset + 3 s, then 0 |
| Fade | FadeInThemeAnimation on the dots when leaving the indeterminate state |
| Determinate to paused | indicator opacity to 0.5 over 0.25 s; paused back to determinate in 0.25 s |
| Updating to determinate | RepositionThemeAnimation on the indicator |

The first dot rides first; the others follow, so the five dots bunch up in the middle and spread out at the edges [inference from the keyframe offsets]. The Windows 10 SDK 10586 ProgressBar has min height 4 and a pause opacity of 0.6 in the dark and light themes and 1 in high contrast (S35).

WP8.1 ProgressRing (S34, S33). The ring is 57.5 wide and high (ProgressRingThemeSize); dots are circles 6.5 across with margin 7.5; Large size shows a sixth dot, Small shows five. Foreground is the accent. When active the background overlay goes to 0.8 opacity. Each dot has its own rotation and a visibility window; storyboard length 3.47 s, repeating forever:

| Dot | Start offset | Opacity window |
|---|---|---|
| 1 to 6 | 0, 0.167, 0.334, 0.501, 0.668, 0.835 s | 1 for 3.21 s, 0 at 3.22 s, then 0 until 3.47 s |

Each dot's rotation angle keyframes (dot 1): -110 at 0 (spline 0.13,0.21,0.1,0.7), 10 at 0.433 s (spline 0.02,0.33,0.38,0.77), 93 at 1.2 s, 205 at 1.617 s (spline 0.57,0.17,0.95,0.75), 357 at 2.017 s (spline 0,0.19,0.07,0.72), 439 at 2.783 s, 585 at 3.217 s (spline 0,0,0.95,0.37). Dot n is offset by -6 degrees per step (dot 2 starts at -116, dot 6 at -140). That is one and a half turns in 3.2 s with a slow, fast, slow rhythm. Windows 10 SDK 10586 ProgressRing minimum size is 20 and sizes dots from template settings at run time (S36).

### 5.10 Message dialogs and content dialogs

WP8: use the standard dialog. A single button is left aligned; multiple buttons are centered [community claim, S12, 2014-03]. Avoid custom dialogs.

WP8.1 ContentDialog (S33, S34, 2015-02-03) [verified: primary source]:

| Part | Value |
|---|---|
| Background | PhoneChrome (#1F1F1F dark, #DDDDDD light) over a dimming layer #99000000 dark or #99FFFFFF light |
| Layout | full width panel; three rows (title min 19, content min 35, buttons min 45) and two equal columns for the buttons |
| Title | SemiBold 25.5, margin 19,33.5,19,0 |
| Content | Normal 18.14, margin 19,16.5,19,0 |
| Button hosts | left 19,24,9.5,9.5 and right 9.5,24,19,9.5, so two buttons share the width |
| Landscape | panel width 400, aligned left |
| MessageDialog styles | title SemiBold 25.5 line height 31.5 spacing 3; content 18.14 line height 21.5 |

Windows 10 SDK 10586 ContentDialog (S35): width 320-548, height 184-756, button width 130-202 and height 32, title max height 56, title margin 24,18,24,0, content margin 24,0,24,0, border 1. Open and close animation timings were not read in the 10586 file.

W10M ContentDialog: title optional, content required, at least one safe "close" button. Up to three buttons: primary (leftmost, "do it"), secondary (middle) and close (rightmost, safe). One dialog at a time per window. The back button closes the dialog with the close result. A default button gets the accent treatment [verified: primary source, S25, 2026-07-17]. The OK/Cancel pair puts OK left [verified: primary source, S25].

### 5.11 Date and time pickers (the loopers)

WP8 and 8.1 pickers open a full-screen page with three looping columns (day, month, year, or hour, minute, am/pm) that snap and wrap, with accept and cancel in an app bar. This is from memory of the Toolkit and SDK pickers [inference]. The current Windows DatePicker is the same three-field idea in a flyout that expands vertically from the middle [verified: primary source, S28, 2026-09-21]. Nonstandard pickers should look like the ringtone picker in Settings [verified: primary source via blog, S12].

### 5.12 Tilt effect

The press feedback for every tappable item. No color change on touch; only the tilt [verified: primary source via blog, S12, 2014-03]. The Windows Phone Toolkit's TiltEffect.cs has these constants: maximum tilt 0.3 rad (about 17 degrees), maximum depression 25 px, a return of 100 ms after a 200 ms delay, linear unless UseLogarithmicEase is set [verified: primary source, S41, TiltEffect.cs:39-96, 544-565]; S14 is an older copy with the same numbers. The element tilts toward the touch point. With the touch at (x, y) as fractions of the element, the tilt is (|x - 0.5| + |y - 0.5|) x 0.3 rad, split between rotations about the two axes, and the depression is (1 minus that share) x 25, so the center sinks 25 px with no turn and an edge midpoint turns 0.15 rad and sinks 12.5 [verified: primary source, S41, TiltEffect.cs:715-749]. When the finger leaves the element the tilt pauses: the element returns to flat, and tilts again if the finger comes back while still down [verified: primary source, S41, TiltEffect.cs:593-597, 689-697]. Controls can opt out. In Flutter: a `Transform` with a perspective matrix, driven by pointer down position, with the return animation as above. This is the cheapest part of the look to get right and the most recognizable. In WinRT (WP8.1) the same press feedback is the PointerDownThemeAnimation and PointerUpThemeAnimation, used 18 and 31 times in the control templates; the SDK XAML names them without parameters, so the tilt angle, depth and duration for WP8.1 are not in the files [verified: primary source, S34, 2015-02-03, for the absence]. WinUI's phone code (S42) was not found to hold them either.

### 5.13 The hamburger and SplitView on W10M

SplitView has Overlay, Inline, CompactOverlay and CompactInline modes. The compact strip is 48 px by default, the open pane is set by OpenPaneLength (296 in the docs' sample; 320 is the usual value) [verified: primary source, S20, 2026-12-08]. On phones the pane is normally hidden (overlay) and the hamburger button at top left opens it; this is how W10M apps replaced the Pivot and Panorama patterns [inference]. NavigationView wraps SplitView with menu items and has a top style too [verified: primary source, S19 neighbor; page read as a first-lines summary only]. The W10M breakpoints are 640 and 1008 epx [verified: primary source, S29, 2026-07-14].

## 6. Motion

### 6.1 Principles

Two kinds: transitions (user-triggered, mental breadcrumbs, bigger for app-to-app, smaller within an app) and animations (local feedback, not always user-triggered, for example the lock screen hop). Motion must teach, give feedback, serve info without taps and show direction. The system uses two or four direction variants, as in a matrix of forward-in, forward-out, backward-in and backward-out [verified: primary source, S9, 2021-10-19].

### 6.2 Easing

Entering objects use logarithmic easing (a soft landing). Leaving objects use exponential easing (tension then a fast exit). SCurve is for large moves where logarithmic feels jarring [verified: primary source, S9]. In Flutter, a logarithmic curve is `Curves.easeOutCubic` as a close stand-in, or a custom `Curve` with `log(t + 1) / log(2)`, the formula in the sample code [community claim, S14]. Exponential is `Curves.easeInExpo`. The S-curve is `Curves.easeInOutCubic` ([inference]); no file read on 2026-12-11 gives its shape.

The Toolkit's own eases are Silverlight's ExponentialEase: exponent 6 on the turnstile and its feathering, EaseIn going out and EaseOut coming in, and exponent 15 EaseOut on the toggle switch [verified: primary source, S41]. Its LogarithmicEase (the formula above) sits on a Silverlight easing function, whose mode defaults to EaseOut, so the tilt plays the flipped curve [inference, S41 TiltEffect.cs:759-766]. Microsoft's page for ExponentialEase shows its formula only as a picture; f(t) = (e^(a t) - 1) / (e^a - 1) for EaseIn, and 1 - f(1 - t) for EaseOut, is our reading [inference].

### 6.3 Page transitions

The WP Toolkit had four: Turnstile (between contextually different areas), Swivel (partial and transient UI), Slide (stay in context, no forward navigation) and Tilt [community claim, S12, 2014-03]. Turnstile is the signature one: the old page rotates out around its left edge like a door, then the new one rotates in. The Toolkit's storyboards give the numbers [verified: primary source, S41, Transitions/Storyboards/Turnstile*.xaml, TransitionFrame.cs:196, 265-292]:

| Storyboard | Angle | Time and ease | Opacity |
|---|---|---|---|
| Forward out (old page) | 0 to 50 degrees | 250 ms, exponential EaseIn, exponent 6 | 1 until 240 ms, 0 at 250 ms |
| Forward in (new page) | -80 to 0 degrees | 350 ms, exponential EaseOut, exponent 6 | 0 to 1 over the first 10 ms |
| Backward out (top page) | 0 to -80 degrees | 250 ms, EaseIn, exponent 6 | as forward out |
| Backward in (page below) | 50 to 0 degrees | 350 ms, EaseOut, exponent 6 | as forward in |

The swivel turns about the horizontal axis (PlaneProjection RotationX, no centre set, so the element's middle by the WP8.1 default; the same Silverlight default is [inference]). The Toolkit's CustomMessageBox uses the backward pair [verified: primary source, S41, Transitions/Storyboards/Swivel*.xaml, CustomMessageBox.cs, read 2026-12-11]:

| Storyboard | Angle | Time and ease | Opacity |
|---|---|---|---|
| Backward in | -45 to -30 degrees linear over 200 ms, then to 0 by 350 ms | EaseOut, exponent 6, on the last part | 0 until 200 ms, 1 at 210 ms |
| Backward out | 0 to 60 degrees | 250 ms, EaseIn, exponent 6 | 1 until 240 ms, 0 at 250 ms |
| Forward in | -45 to 0 degrees | 350 ms, EaseOut, exponent 6 | 1 |
| Forward out | 0 to 90 degrees | 250 ms, EaseIn, exponent 15 | 1 until 240 ms, 0 at 250 ms |
| Full screen in | -30 to 0 degrees | 350 ms, EaseOut, exponent 6 | 1 |
| Full screen out | 0 to 30 degrees | 250 ms, EaseIn, exponent 1 | 1 until 240 ms, 0 at 250 ms |

The slides move 200 px and fade, and every keyframe, moves and fades alike, eases out with exponent 6. Up and down take 350 ms in and 250 ms out; left and right take 500 ms in and 300 ms out. Each FadeOut storyboard keeps moving the way its name says: SlideUpFadeOut goes from 0 to -200 [verified: primary source, S41, Transitions/Storyboards/Slide*.xaml, read 2026-12-11].

The page turns about its left edge (CenterOfRotationX 0), and the in storyboard starts when the out one completes, so a turnstile takes 600 ms. The feathered turnstile (TurnstileFeatherEffect.cs:30-114) turns marked items one after another instead of the page: 350 ms, from -80 degrees, 40 ms apart coming in forward; 250 ms, to 50 degrees, 50 ms apart going out forward; 350 ms from 50 degrees, 50 ms apart coming back; 250 ms to -80 degrees, 40 ms apart leaving backward; each item about an axis at -0.2 of its own width, with the same exponent 6 eases [verified: primary source, S41]. Each item takes the full time, so a feathered transition grows with the number of items [inference from the code].

WinUI's phone code (S42) has its own numbers for the same transitions, in WinRT pixels (multiply distances by 1.25 for WP8 pixels; S45). winphone_ui uses them only where the Toolkit has no number [verified: primary source, S42, NavigateTransitionHelper.h:113-133, ThemeTransitions.cpp; WP8.1 lineage is an inference]:

| Transition | WinUI numbers |
|---|---|
| Turnstile | exponential ease, exponent 6; in from 80 degrees, out to 50; out over 0-128 ms, in over 128-556 ms; feather stagger 33 ms and feather scale 0.5; axis at -0.1 of the width and -100 in depth (ThemeTransitions.cpp:8-12) |
| Slide | exponential ease, exponent 6, offset 200 |
| Entrance | old page fades out over 150 ms (spline 0.7,0 1,0.5); the new page appears at 150 ms with no fade, 140 below its place, and slides up by 450 ms (spline 0.1,0.9 0.2,1.0). Going back, the top page drops 140 over 150 ms and vanishes, then the page below fades in over 300 ms (ThemeTransitions.cpp:3141-3250) |
| A second slide and fade (ThemeTransitions.cpp:1545-1592) | exit offset 150, entrance offset -200, the entrance splines, 150 ms out and 300 ms in |
| Continuum | see below |

The continuum transition is the WP8.1 page transition that flies a tapped item, such as a list item's title, to the next page while the rest of the old page turns away; the WP8.1 SDK documents it as ContinuumNavigationTransitionInfo [verified: primary source, S47, 2015-02-03]. WinUI's code for it (ThemeTransitions.cpp:1903-2160, S42) [verified: primary source] has these keyframes, as read; which value moves which part is our summary and has not been checked frame by frame [inference]:

| Direction | Keyframes (ms) | Values |
|---|---|---|
| Forward out | 0, 100, 120, 250 | the old page rotates 80 degrees about X and drops 200; the flying item scales 1.5; origin 0,1 |
| Forward in | 267 plus 0, 100, 167, 350 (staggered) | background scale 0.9; the target rotates from -50 about X; translations 200 down and -40 up; scale 1.5 |
| Backward out | 0, 240, 250 | background offset 200 |
| Backward in | 267 plus 0, 200, 350 | rotation from -90 about X; translation -20 |

W10M replaced them with Entrance (slide up and fade, "start over"), Drill in (deeper), Slide (siblings) and Suppress [verified: primary source, S24, 2026-03-26]. The SDK files hold no turnstile or continuum storyboards: the WP8.1 default Frame style only adds a NavigationThemeTransition to its ContentTransitions, and the generic file has no ContinuumNavigationTransitionInfo, CommonNavigationTransitionInfo or turnstile keyframes (a search of S33 and S34, and of S35 and S36, found none). Other transitions the templates use are EntranceThemeTransition, ContentThemeTransition, PopupThemeTransition, ReorderThemeTransition and AddDeleteThemeTransition. So the SDK XAML holds no page transition durations or easing [verified: primary source for the absence, S34, S36]; the Toolkit (S41) and WinUI (S42) are where they live. Continuum is also the name of the 2015 phone-to-monitor feature, which asks apps only to adapt layout to a larger window and has nothing to do with the page transition [inference, no source fetched]. The Toolkit's swivel and slide storyboards sit in the same folder as the turnstile ones and are still unread.

### 6.4 Entrance animations

The Panoramic Entrance draws the eye across the main navigation as the app opens [verified: primary source, S9]. Other items, such as list item staggering ("feathering"), edit box expansion animating instead of snapping, and panorama sections animating off when the user changes section, are mentioned in S6 and S9 [verified: primary source]. Of these, only the feathering has numbers in the sources read: the Toolkit's TurnstileFeatherEffect (section 6.3, S41).

## 7. Iconography

- App bar icons are simple, one color, two-dimensional glyphs inside a circle. No gradients, no repurposing existing icons, and create a new icon when a metaphor has none [verified: primary source via blog, S12, 2014-03]. Circled means action [verified: primary source via blog, S12]. The SDK shipped a set of PNGs for the WP7/8 app bar (add, check, close, delete, edit, folder, minus, next, ok, pin, refresh, save, search, share, and others) [inference from memory; the SDK names are not in a fetched page]. Those images are Microsoft's and are not for us to copy.
- Windows 10 Mobile moved to the Segoe MDL2 Assets icon font (Segoe UI Symbol before it), later Segoe Fluent Icons. Glyphs are in the Private Use Area, share one fixed box, and are meant to be layered or colored. They do not work in tiles [verified: primary source, S21, 2026-12-10 read].
- Our route: draw our own glyph set as a Flutter icon font (or SVG-to-font) in the same style: thin 2 px strokes, inside a circle for the classic app bar. The glyph set is a separate piece of work (section 9) and carries no Microsoft artwork.

## 8. Licensing and naming

### 8.1 What can be recreated freely

Design languages are not copyrightable as ideas. We can recreate layouts, behaviors, motion curves, the idea of a 12 px grid and color values (a hex value is a fact, though the palette as published is Microsoft's choice; we can ship our own names and slightly different values if a lawyer asks) [inference, not legal advice]. Microsoft's design pages are meant to teach this, and the WP8 theme file names (PhoneAccentBrush and so on) are API names we do not need: use our own.

### 8.2 What cannot be bundled

- Segoe WP, Segoe UI and Segoe MDL2 Assets are Microsoft fonts. The Segoe UI page lists them as "exclusively included with Microsoft products" and points to a separate licensing program for redistribution [verified: primary source, S22, 2025-08-08]. The icon-font page does not state a redistribution license and tells readers to check the license at the font's link [verified: primary source, S21]. The phone ships them as system fonts. A Flutter app on the 920 can name the family and get the system font; an app on any other device cannot [inference].
- Selawik is Microsoft's open replacement for Segoe UI, under the SIL OFL 1.1, so it can be bundled. The repo says it lacks kerning and hinting parity [verified: primary source, S23, 2026]. It is the default candidate for a bundled fallback. Alternatives under OFL with a similar humanist feel (Open Sans, Noto Sans) work, but Selawik is closest to Segoe UI. Selawik has no Light-weight metrics we verified; weights are not stated on the repo page [inference].
- The Windows Phone SDK icon PNGs, tile templates and the TiltEffect.cs source (a Microsoft sample, 2010 header) should not be copied. We re-derive the numbers, not the code ([inference]; check the sample's license before quoting more than constants).

### 8.3 Naming

"Metro" was dropped by Microsoft in August 2012, widely reported as a response to a possible claim by Metro AG, the German retailer; Microsoft called it an internal codename [verified: primary source, S17 is a news report; community claim for the motive, S17, 2012-08]. The official name became "Microsoft design language", then Fluent [community claim, S16]. Trademarks to avoid in a package name or marketing: Metro, Modern UI, Windows, Windows Phone, Microsoft, Segoe, Fluent, Lumia (a Nokia/Microsoft mark). Describing compatibility in text ("inspired by the Windows Phone look") is nominative use and should be safe, but a package name is a product name [inference, not legal advice].

Proposed name: tessera_ui (pub.dev package `tessera_ui`, widget prefix `Tess`, for example `TessApp`, `TessPivot`). A tessera is one tile in a mosaic, which points at the tile grid without a Microsoft word in it. Second choice: slate_ui (a flat dark slab). We did not check pub.dev for name availability, and "tessera" is used by other projects; confirm before reserving the name. Avoid "metro_ui" because of the Metro AG episode and because the name is already common on pub.dev and npm for unrelated things ([inference]).

### 8.4 The Cupertino precedent

Cupertino recreates Apple's look in Flutter without bundling Apple's fonts. Its text styles name the system font family and rely on the device to supply it; on iOS that renders San Francisco, elsewhere it falls back [inference from memory of the Flutter source; the Flutter API page fetched in this pass did not say, so this is unverified]. The same pattern fits here: name "Segoe WP"/"Segoe UI" first in the font-family fallback list so the 920 and 1020 use their own system fonts, then fall back to a bundled OFL font on other platforms. Check whether Flutter on this project's embedder can see the phone's system fonts at all; this embedder is custom (see [18-flutter-engine-scoping.md](18-flutter-engine-scoping.md)), so font fallback is an open item ([inference]).

## 9. A first outline of the Flutter library

Naming below uses the working prefix `Tess`. The sizes are rough engineer-days on the library alone, not counting the porting work on the phone. They assume one engineer who knows Flutter.

### 9.1 Foundations (build first, about 8-10 days)

1. TessThemeData and TessTheme (InheritedWidget): dark and light backgrounds, an accent color, the 20 named accents, the brush set from 3.4, the text styles from 2.3 as `TessTextTheme`, constants for spacing (12, 24), touch targets and the 95 px bottom pad. About 3 days.
2. TessTextStyles with font fallback list ["Segoe WP", "Segoe UI", bundled OFL font]. 1 day.
3. TessApp: wraps WidgetsApp, injects the theme, a back-button handler (WP has a hardware back button, which maps to Android-style `PopScope`), and the default page transition. 2 days.
4. TessTilt (the press effect, 5.12) and TessTappable, which every button and list item reuses. 2-3 days. Build this early; it sets the feel.
5. Motion tokens: curves and durations from 6.2. 1 day.

### 9.2 Routes and transitions (about 6-8 days)

1. TessTurnstilePageRoute (forward in, forward out, backward in, backward out). 3 days.
2. TessSlidePageRoute, TessSwivelPageRoute. 2 days.
3. W10M set: Entrance, Drill, Suppress. 1-2 days.

### 9.3 Page scaffolding (about 8-10 days)

1. TessPage with the application title, the page title (lowercase) and the content area at the 12/24 margins. 2 days.
2. TessAppBar (default and minimized, ellipsis, labels, menu items lowercased, circled icons, 72 px height, landscape on the side). 4-5 days; the slide-up expansion and the landscape variant take the time.
3. TessCommandBar (W10M): compact, minimal, hidden, labels bottom or right, overflow. 3 days.
4. TessSystemTray (status bar color, progress). 1 day, plus a platform check on whether the embedder exposes the status bar at all.

### 9.4 Navigation containers (about 12-15 days)

1. TessPivot: lowercase headers in the large light font, cyclic swipe, header peek, header slide, lazy pages. 5-6 days. The cyclic behavior and header animation are the hard parts.
2. TessPanorama (and TessHub): layered parallax (background, title, section titles, sections), wraparound, section memory. 6-7 days.
3. TessSplitView / TessNavigationView with a hamburger (W10M). 3 days.

### 9.5 Lists and input controls (about 15-20 days)

1. TessListTile, text-hierarchy list items with tilt (and no selection state). 2 days.
2. TessGroupedList with sticky letter headers and TessJumpList (letter grid, disabled letters), plus a SemanticZoom-like container. 5-6 days.
3. TessToggleSwitch, TessCheckBox, TessRadio, TessSlider. 4 days.
4. TessTextField (the thick outlined box, edit-state colors). 2 days.
5. TessProgressBar and TessProgressDots (indeterminate dots, determinate bar, block bar). 2-3 days. Tune the dot timing against a real phone.
6. TessButton (outlined, border 3 px, tilt). 1 day.

### 9.6 Dialogs, pickers and tiles (about 10-12 days)

1. TessMessageDialog and TessContentDialog. 2-3 days.
2. TessDatePicker and TessTimePicker (looping columns, full-page) and TessListPicker. 5-6 days. Looping wheels are the hardest single widget.
3. TessTile (small, medium, wide, flip/iconic/cycle looks) for in-app grids. 3 days.

### 9.7 Icons, catalog, tests (about 10-15 days)

1. The TessIcons font: about 50 original glyphs with circled variants. 5-7 days of design plus build.
2. A gallery app, golden tests and a theme switcher, which is also the on-phone test for the 920 and 1020. 4-5 days.
3. Accessibility pass (text scale, contrast in light theme). 2 days.

Total: about 70-90 engineer-days (3.5-4.5 months) for a classic-look library with W10M variants of the app bar, dialogs and navigation, before any phone-specific performance work ([inference]). Add the open items in section 10 as risk.

Order, short form: theme and text, tilt and tappable, app and routes, page and app bar, Pivot, list and controls, Panorama, dialogs and pickers, jump list, W10M variants, icons, gallery. Anything that can ship earlier as a useful slice is a Pivot app with an app bar and tilt buttons, about 25-30 days.

Performance note: the software-rendered Flutter engine on the 920 ran an animated sample at a usable rate (see [19-flutter-projects-on-the-920.md](19-flutter-projects-on-the-920.md)), but Cupertino scenes were measured slow there. Tilt, turnstile and the looper wheels are transform-heavy. Plan to measure them on the phone before committing to the 3-D look ([inference]).

## 10. Gaps and next steps

Closed by the SDK files on the PC (S31-S36, no download, read 2026-12-10): the accent hex list, the dark and light brush values for WP8 and WP8.1, chrome colors, the WP8 and WP8.1 type ramps, the Windows 10 SDK 10586 type ramp, Pivot, Hub, CommandBar, ToggleSwitch, check box, radio, button and ContentDialog metrics, and the progress bar and progress ring dot count, size and timing (sections 2 to 5).

Closed on 2026-12-11 (S37-S47): the turnstile, feathering and toggle switch numbers from the Toolkit; the entrance, continuum and WinUI turnstile numbers from WinUI's phone code; the WP8 tilt formula and its behavior when the finger leaves; the WP8 Panorama, Pivot and page template margins; the app bar icon size and button count; the tile sizes; Segoe WP's weights and line height; and the scale between WP8 and WP8.1 pixels (sections 0, 2, 5 and 6).

Still open after reading the files:

1. Page transitions. The S-curve's shape has no source. The turnstile and entrance numbers have not been timed against the 1020.
2. The PointerDownThemeAnimation and PointerUpThemeAnimation numbers (tilt angle, depth, duration). The XAML names the animation and the runtime holds the values; WinUI's phone code was not found to hold them. The Toolkit's TiltEffect.cs (S41) is the number source for the WP8 tilt.
3. Tile pixel sizes for 720p and 1080p, and the Start screen grid metrics. S46 gives one set of tile sizes; the manifest schemas under `Windows Phone Kits\8.1\Include\WinRT` list no pixel sizes.
4. WP8 Silverlight indeterminate progress timing. The WP8 bar template names five 4 x 4 squares but animates them in code inside Microsoft.Phone.dll. The WP8.1 timing (section 5.9) is verified and is the closest stand-in. Filming the 1020 at 60 fps and stepping through frames would check the WP8 look.
5. The ApplicationBar's expand time and its label size, and the 95 px space under scrolling content (S12 only). The pickers come from the Windows Phone Toolkit and are unread.
6. W10M specifics beyond the shared 10586 dictionary: that file has no phone-only overrides, so the hamburger pane widths on phones, the status bar behavior and Continuum layout rules come from the docs (S20, S29) only.
7. The Windows Phone UI Design and Interaction Guide PDF (WP7-era), which has the Photoshop templates and the most precise numbers. A Wayback Machine copy exists in community lists, but we did not locate a URL here. Downloading it needs the owner's yes under the repo rules.
8. Whether the project's Flutter embedder can use the phone's installed Segoe fonts.
9. A legal read of the font and trademark points (this doc is not legal advice).
10. Closed on 2026-12-11: the WP8 Panorama's layer speeds come from widths, in Microsoft.Phone.dll (S37, read as IL): a slow layer moves at (its width less 0.8 of the screen) over the sections' width, with the screen's width as the floor for both; the title adds 0.625 of the screen to its width; a solid background stays still, a gradient is as wide as the sections, and an image is as wide as its pixels (Panorama.UpdateBackground). Section titles move with sections no wider than the screen (S6 and the S37 PanoramaItem template). S6 has the title slower than the background art; with the formula that depends on the widths. The WP8.1 hub's speeds are not in any file read.
11. Closed on 2026-12-11: a hub of two sections does not wrap, and hub sections are 90% of the window wide [verified: primary source, S48]. That three or more wrap is [inference] from WinUI's Hub code (S42, Hub_Partial.h) and the S34 template's wrap transforms.

Everything else in this doc is usable as a spec for the first slice: theme, text, tilt, tappable, turnstile route, page and Pivot.
