// Draws News Online's icons for every platform from the mark in
// lib/app/ui/widgets/logo.dart.
//
// Run from the project folder after changing the mark:
//
//   flutter test tool/generate_icons.dart

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/ui/widgets/logo.dart';

typedef Draw = void Function(Canvas canvas, Rect frame);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('draws the icons', () async {
    await _android();
    await _web();
    await _ios();
    await _macos();
    await _windows();
  });
}

/// A square icon with rounded corners, the page filling about half.
void _rounded(Canvas canvas, Rect frame) =>
    NewsOnlineMark.paintIcon(canvas, frame);

/// The background to the edges, for platforms that cut their own shape.
Draw _fullBleed({required double visible}) =>
    (canvas, frame) =>
        NewsOnlineMark.paintIcon(canvas, frame, corner: 0, visible: visible);

Future<void> _android() async {
  const res = 'android/app/src/main/res';
  const densities = {
    'mdpi': 1.0,
    'hdpi': 1.5,
    'xhdpi': 2.0,
    'xxhdpi': 3.0,
    'xxxhdpi': 4.0,
  };
  for (final MapEntry(key: density, value: scale) in densities.entries) {
    final folder = '$res/mipmap-$density';
    // Before Android 8: the icon as it is.
    await _png('$folder/ic_launcher.png', (48 * scale).round(), _rounded);
    // Android 8 and later: layers the launcher shapes and moves.
    final layer = (108 * scale).round();
    await _png(
      '$folder/ic_launcher_background.png',
      layer,
      NewsOnlineMark.paintBackground,
    );
    await _png(
      '$folder/ic_launcher_foreground.png',
      layer,
      (canvas, frame) => NewsOnlineMark.paintPage(canvas, frame),
    );
    // Android 13 and later: themed icons, tinted to the wallpaper.
    await _png(
      '$folder/ic_launcher_monochrome.png',
      layer,
      (canvas, frame) =>
          NewsOnlineMark.paintPage(canvas, frame, monochrome: true),
    );
  }
  File('$res/mipmap-anydpi-v26/ic_launcher.xml')
    ..createSync(recursive: true)
    ..writeAsStringSync('''
<?xml version="1.0" encoding="utf-8"?>
<!-- Made by tool/generate_icons.dart. -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />
</adaptive-icon>
''');
}

Future<void> _web() async {
  await _png('web/favicon.png', 32, _rounded);
  await _png('web/icons/Icon-192.png', 192, _rounded);
  await _png('web/icons/Icon-512.png', 512, _rounded);
  // Maskable icons keep the page inside the middle 80%, which every mask
  // shows.
  await _png('web/icons/Icon-maskable-192.png', 192, _fullBleed(visible: 80));
  await _png('web/icons/Icon-maskable-512.png', 512, _fullBleed(visible: 80));
  // iPhones and iPads round the corners themselves.
  await _png(
    'web/icons/apple-touch-icon.png',
    180,
    _fullBleed(visible: 72),
    opaque: true,
  );
}

Future<void> _ios() async {
  const folder = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
  const sizes = {
    'Icon-App-20x20@1x.png': 20,
    'Icon-App-20x20@2x.png': 40,
    'Icon-App-20x20@3x.png': 60,
    'Icon-App-29x29@1x.png': 29,
    'Icon-App-29x29@2x.png': 58,
    'Icon-App-29x29@3x.png': 87,
    'Icon-App-40x40@1x.png': 40,
    'Icon-App-40x40@2x.png': 80,
    'Icon-App-40x40@3x.png': 120,
    'Icon-App-60x60@2x.png': 120,
    'Icon-App-60x60@3x.png': 180,
    'Icon-App-76x76@1x.png': 76,
    'Icon-App-76x76@2x.png': 152,
    'Icon-App-83.5x83.5@2x.png': 167,
    'Icon-App-1024x1024@1x.png': 1024,
  };
  for (final MapEntry(key: name, value: size) in sizes.entries) {
    // iOS rounds the corners and wants no transparency.
    await _png('$folder/$name', size, _fullBleed(visible: 72), opaque: true);
  }
}

Future<void> _macos() async {
  const folder = 'macos/Runner/Assets.xcassets/AppIcon.appiconset';
  for (final size in [16, 32, 64, 128, 256, 512, 1024]) {
    // macOS icons are rounded squares with a margin around them.
    await _png('$folder/app_icon_$size.png', size, (canvas, frame) {
      final side = frame.width * 0.805;
      NewsOnlineMark.paintIcon(
        canvas,
        Rect.fromCenter(center: frame.center, width: side, height: side),
        simple: size < 64,
      );
    });
  }
}

/// windows/runner/resources/app_icon.ico, one PNG per size.
Future<void> _windows() async {
  const sizes = [16, 24, 32, 48, 64, 128, 256];
  final images = [for (final size in sizes) await _encode(size, _rounded)];
  final header = BytesBuilder()
    ..add(_le16(0))
    ..add(_le16(1))
    ..add(_le16(sizes.length));
  var offset = 6 + 16 * sizes.length;
  for (final (index, size) in sizes.indexed) {
    final data = images[index];
    header
      ..addByte(size == 256 ? 0 : size)
      ..addByte(size == 256 ? 0 : size)
      ..addByte(0)
      ..addByte(0)
      ..add(_le16(1))
      ..add(_le16(32))
      ..add(_le32(data.length))
      ..add(_le32(offset));
    offset += data.length;
  }
  for (final data in images) {
    header.add(data);
  }
  File('windows/runner/resources/app_icon.ico')
      .writeAsBytesSync(header.takeBytes());
}

Future<void> _png(
  String path,
  int size,
  Draw draw, {
  bool opaque = false,
}) async {
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(await _encode(size, draw, opaque: opaque));
  stdout.writeln('$path ($size×$size)');
}

Future<Uint8List> _encode(int size, Draw draw, {bool opaque = false}) async {
  final recorder = ui.PictureRecorder();
  final frame = Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble());
  draw(Canvas(recorder, frame), frame);
  final image = await recorder.endRecording().toImage(size, size);
  try {
    if (!opaque) {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      return png!.buffer.asUint8List();
    }
    final rgba = await image.toByteData();
    return _rgbPng(size, rgba!.buffer.asUint8List());
  } finally {
    image.dispose();
  }
}

/// A PNG with no alpha channel, as App Store icons must be.
Uint8List _rgbPng(int size, Uint8List rgba) {
  final rows = BytesBuilder();
  for (var y = 0; y < size; y++) {
    rows.addByte(0); // No filter.
    for (var x = 0; x < size; x++) {
      final i = (y * size + x) * 4;
      rows
        ..addByte(rgba[i])
        ..addByte(rgba[i + 1])
        ..addByte(rgba[i + 2]);
    }
  }
  final header = BytesBuilder()
    ..add(_be32(size))
    ..add(_be32(size))
    ..add([8, 2, 0, 0, 0]); // 8 bits, RGB.
  return (BytesBuilder()
        ..add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        ..add(_chunk('IHDR', header.takeBytes()))
        ..add(_chunk('IDAT', zlib.encode(rows.takeBytes())))
        ..add(_chunk('IEND', const [])))
      .takeBytes();
}

List<int> _chunk(String type, List<int> data) {
  final typed = [...type.codeUnits, ...data];
  return [..._be32(data.length), ...typed, ..._be32(_crc32(typed))];
}

int _crc32(List<int> bytes) {
  var crc = 0xFFFFFFFF;
  for (final byte in bytes) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}

List<int> _be32(int value) => [
  (value >> 24) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 8) & 0xFF,
  value & 0xFF,
];

List<int> _le16(int value) => [value & 0xFF, (value >> 8) & 0xFF];

List<int> _le32(int value) => [
  value & 0xFF,
  (value >> 8) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 24) & 0xFF,
];
