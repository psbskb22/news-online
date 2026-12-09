import 'package:material_ui/material_ui.dart';

/// News Online's mark: a front page, its corner folded, on the brand's
/// red-orange.
///
/// It is drawn on a 108-unit square, the size of an Android adaptive
/// icon. The page sits in the middle 66 units, the part every launcher
/// shape shows, so the same drawing makes every platform's icon (see
/// `tool/generate_icons.dart`) and the logo in the app.
abstract final class NewsOnlineMark {
  /// The design square, in units.
  static const units = 108.0;

  static const backgroundLight = Color(0xFFCB4A1E);
  static const backgroundDark = Color(0xFF8F280B);
  static const page = Color(0xFFFFFFFF);
  static const fold = Color(0xFFF2D3C7);
  static const masthead = Color(0xFFB33B15);
  static const picture = Color(0xFFF6C4B2);
  static const text = Color(0xFF5E4842);

  // The page, in units.
  static const _left = 35.0;
  static const _top = 30.0;
  static const _right = 73.0;
  static const _bottom = 78.0;
  static const _corner = 4.5;
  static const _foldSize = 9.0;

  /// Paints the background on [rect]: red-orange, lighter at the top
  /// left.
  static void paintBackground(Canvas canvas, Rect rect) {
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [backgroundLight, backgroundDark],
        ).createShader(rect),
    );
  }

  /// Paints the page with the 108-unit design square on [design].
  ///
  /// [simple] draws fewer, bolder lines, for icons a few dozen pixels
  /// wide. [monochrome] draws only a white silhouette with the page's
  /// contents cut out, for icons the system tints.
  static void paintPage(
    Canvas canvas,
    Rect design, {
    bool simple = false,
    bool monochrome = false,
  }) {
    canvas
      ..save()
      ..translate(design.left, design.top)
      ..scale(design.width / units);
    final pagePath = _pagePath();
    final contents = _contents(simple: simple);
    if (monochrome) {
      canvas.saveLayer(const Rect.fromLTWH(0, 0, units, units), Paint());
      canvas.drawPath(pagePath, Paint()..color = page);
      canvas.drawPath(_foldPath(), Paint()..color = const Color(0x80FFFFFF));
      final cut = Paint()..blendMode = BlendMode.clear;
      for (final (rect, _) in contents) {
        canvas.drawRRect(rect, cut);
      }
      canvas.restore();
    } else {
      canvas.drawPath(
        pagePath.shift(const Offset(0, 1.4)),
        Paint()
          ..color = const Color(0x47000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6),
      );
      canvas.drawPath(pagePath, Paint()..color = page);
      canvas.drawPath(_foldPath(), Paint()..color = fold);
      for (final (rect, color) in contents) {
        canvas.drawRRect(rect, Paint()..color = color);
      }
    }
    canvas.restore();
  }

  /// Paints the whole icon into [frame]: the background in a square with
  /// corners rounded by [corner] (a share of the width), and the page.
  /// [visible] is how many design units fit across [frame]: 72 makes the
  /// page fill about half of it.
  static void paintIcon(
    Canvas canvas,
    Rect frame, {
    double corner = 0.22,
    double visible = 72,
    bool? simple,
  }) {
    final shape = RRect.fromRectAndRadius(
      frame,
      Radius.circular(frame.width * corner),
    );
    canvas
      ..save()
      ..clipRRect(shape);
    paintBackground(canvas, frame);
    canvas.restore();
    final size = frame.width * units / visible;
    paintPage(
      canvas,
      Rect.fromCenter(center: frame.center, width: size, height: size),
      simple: simple ?? frame.width < 48,
    );
  }

  /// The page's outline, its top right corner cut where it folds.
  static Path _pagePath() {
    const radius = Radius.circular(_corner);
    return Path()
      ..moveTo(_left + _corner, _top)
      ..lineTo(_right - _foldSize, _top)
      ..lineTo(_right, _top + _foldSize)
      ..lineTo(_right, _bottom - _corner)
      ..arcToPoint(const Offset(_right - _corner, _bottom), radius: radius)
      ..lineTo(_left + _corner, _bottom)
      ..arcToPoint(const Offset(_left, _bottom - _corner), radius: radius)
      ..lineTo(_left, _top + _corner)
      ..arcToPoint(const Offset(_left + _corner, _top), radius: radius)
      ..close();
  }

  /// The folded corner.
  static Path _foldPath() {
    const x = _right - _foldSize;
    const y = _top + _foldSize;
    return Path()
      ..moveTo(x, _top)
      ..lineTo(x, y - 1.5)
      ..quadraticBezierTo(x, y, x + 1.5, y)
      ..lineTo(_right, y)
      ..close();
  }

  /// The masthead, the picture and the lines of text, with their colours.
  static List<(RRect, Color)> _contents({required bool simple}) {
    (RRect, Color) block(
      double left,
      double top,
      double right,
      double bottom,
      Color color, {
      double radius = 1.5,
    }) => (
      RRect.fromLTRBR(left, top, right, bottom, Radius.circular(radius)),
      color,
    );
    (RRect, Color) line(double left, double top, double right, double height) =>
        block(left, top, right, top + height, text, radius: height / 2);

    final heading = block(40, 35, 59, 40.5, masthead);
    final photo = block(40, 45, 53, 56, picture, radius: 1.8);
    if (simple) {
      return [
        heading,
        photo,
        line(56, 45.5, 68, 3.4),
        line(56, 51.5, 65, 3.4),
        line(40, 60.5, 68, 3.6),
        line(40, 67.5, 60, 3.6),
      ];
    }
    return [
      heading,
      photo,
      line(56, 45.5, 68, 2.4),
      line(56, 49.8, 68, 2.4),
      line(56, 54.1, 64, 2.4),
      line(40, 60.5, 68, 2.4),
      line(40, 65, 68, 2.4),
      line(40, 69.5, 58, 2.4),
    ];
  }
}

/// The app's logo, as on its icon: a square with rounded corners.
class NewsOnlineLogo extends StatelessWidget {
  const NewsOnlineLogo({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: const CustomPaint(painter: _LogoPainter()),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) =>
      NewsOnlineMark.paintIcon(canvas, Offset.zero & size, corner: 0.26);

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}
