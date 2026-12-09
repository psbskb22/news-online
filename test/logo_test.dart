import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/ui/widgets/logo.dart';

/// Draws [paint] on a [size]-pixel square and returns its RGBA pixels.
Future<Uint8List> pixels(int size, void Function(Canvas, Rect) paint) async {
  final recorder = ui.PictureRecorder();
  final frame = Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble());
  paint(Canvas(recorder, frame), frame);
  final image = await recorder.endRecording().toImage(size, size);
  final bytes = await image.toByteData();
  image.dispose();
  return bytes!.buffer.asUint8List();
}

Color at(Uint8List rgba, int size, int x, int y) {
  final i = (y * size + x) * 4;
  return Color.fromARGB(rgba[i + 3], rgba[i], rgba[i + 1], rgba[i + 2]);
}

void main() {
  test('the icon is a rounded square holding a white page', () async {
    const size = 96;
    final icon = await pixels(size, NewsOnlineMark.paintIcon);
    // Rounded corners are see-through; the edges are red-orange.
    expect(at(icon, size, 0, 0).a, 0);
    final edge = at(icon, size, 48, 2);
    expect(edge.r, greaterThan(edge.g + 0.3));
    // The page fills the middle, white where nothing is printed on it.
    expect(at(icon, size, 28, 76), const Color(0xFFFFFFFF));
  });

  test('the adaptive layers keep the page inside the safe zone', () async {
    const size = 108;
    final page = await pixels(size, NewsOnlineMark.paintPage);
    // Launchers may show only the middle 66 units, a circle: nothing of
    // the page may fall outside it.
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final dx = x + 0.5 - 54, dy = y + 0.5 - 54;
        if (dx * dx + dy * dy > 33 * 33) {
          expect(
            at(page, size, x, y).a,
            lessThan(0.25),
            reason: 'pixel ($x, $y) is outside the safe zone',
          );
        }
      }
    }
  });

  test('the themed icon is the page with its print cut out', () async {
    const size = 108;
    final mono = await pixels(
      size,
      (canvas, frame) =>
          NewsOnlineMark.paintPage(canvas, frame, monochrome: true),
    );
    // Paper is solid; the masthead is a hole in it.
    expect(at(mono, size, 37, 75).a, 1);
    expect(at(mono, size, 50, 37).a, 0);
  });

  testWidgets('the logo is drawn at the size asked', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: NewsOnlineLogo(size: 64))),
    );
    expect(tester.getSize(find.byType(NewsOnlineLogo)), const Size(64, 64));
  });
}
