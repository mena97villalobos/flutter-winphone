import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winphone_ui/winphone_ui.dart';

class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph);

  final WinPhoneGlyph glyph;

  @override
  void paint(Canvas canvas, Size size) {
    glyph.paint(canvas, Offset.zero & size, Paint()..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph;
}

void main() {
  testWidgets('the settings glyph is a ring, a hub and eight teeth', (WidgetTester tester) async {
    await tester.pumpWidget(
      Center(
        child: CustomPaint(size: const Size.square(26), painter: _GlyphPainter(WinPhoneGlyph.settings)),
      ),
    );
    expect(
      find.byType(CustomPaint),
      paints
        ..circle(radius: 26 * 0.3)
        ..circle(radius: 26 * 0.1)
        ..line()
        ..line()
        ..line()
        ..line()
        ..line()
        ..line()
        ..line()
        ..line(),
    );
  });

  testWidgets('the download glyph is an arrow down onto a line', (WidgetTester tester) async {
    await tester.pumpWidget(
      Center(
        child: CustomPaint(size: const Size.square(26), painter: _GlyphPainter(WinPhoneGlyph.download)),
      ),
    );
    expect(
      find.byType(CustomPaint),
      paints
        ..line(p1: const Offset(13, 0))
        ..line()
        ..line()
        ..line(p1: const Offset(0, 26), p2: const Offset(26, 26)),
    );
  });

  testWidgets('the new glyphs work as app bar buttons', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(480, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      WinPhoneApp(
        home: WinPhonePage(
          title: 'glyphs',
          body: const SizedBox(),
          appBar: WinPhoneAppBar(
            buttons: <WinPhoneAppBarButton>[
              WinPhoneAppBarButton(glyph: WinPhoneGlyph.settings, label: 'settings', onPressed: () {}),
              WinPhoneAppBarButton(glyph: WinPhoneGlyph.download, label: 'download', onPressed: () {}),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(WinPhoneAppBar), findsOneWidget);
  });
}
