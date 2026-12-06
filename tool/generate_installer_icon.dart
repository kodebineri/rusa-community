// Converts `assets/icon/setup.png` into the multi-size `.ico` used as the NSIS
// installer icon (`!define ICONFILE` in windows/installer.nsi).
//
// The PNG is the source of truth: it is a 757x694 illustration with a
// transparent background, which is not a valid icon size and cannot be fed to
// makensis. This tool centres it on a square canvas, scales it to every size
// Windows asks for, and writes one multi-image ICO.
//
// Usage: dart run tool/generate_installer_icon.dart
//
// Run it after replacing assets/icon/setup.png; the Windows workflow also runs
// it, so a stale committed `.ico` cannot reach a release.

import 'dart:io';

import 'package:image/image.dart' as img;

/// ICO supports up to 256x256. These are the sizes Explorer, the Start menu and
/// the installer pages actually request, so each is stored at native resolution
/// instead of letting Windows downscale one large bitmap.
const List<int> _sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256];

const String _sourcePath = 'assets/icon/setup.png';
const String _targetPath = 'windows/runner/resources/setup_icon.ico';

void main() {
  final source = File(_sourcePath);
  if (!source.existsSync()) {
    stderr.writeln('error: $_sourcePath not found (run from the repo root).');
    exit(1);
  }

  final decoded = img.decodePng(source.readAsBytesSync());
  if (decoded == null) {
    stderr.writeln('error: $_sourcePath is not a readable PNG.');
    exit(1);
  }

  if (decoded.hasAlpha) {
    stdout.writeln('source has alpha; transparency is preserved.');
  }

  // Centre the artwork on a square canvas first, so a non-square source is not
  // distorted when the individual icon sizes are produced.
  final side = decoded.width > decoded.height ? decoded.width : decoded.height;
  final square = img.Image(
    width: side,
    height: side,
    numChannels: 4,
  );
  img.fill(square, color: img.ColorRgba8(0, 0, 0, 0));
  img.compositeImage(
    square,
    decoded,
    dstX: (side - decoded.width) ~/ 2,
    dstY: (side - decoded.height) ~/ 2,
  );

  final frames = <img.Image>[];
  for (final size in _sizes) {
    frames.add(img.copyResize(
      square,
      width: size,
      height: size,
      interpolation: img.Interpolation.cubic,
    ));
  }

  // `encodeIco` is single-image only; build the multi-image file by hand so one
  // `.ico` carries every size.
  final ico = _encodeMultiImageIco(frames);

  final target = File(_targetPath);
  target.parent.createSync(recursive: true);
  target.writeAsBytesSync(ico);

  stdout.writeln('wrote $_targetPath '
      '(${_sizes.join(', ')} px, ${ico.length} bytes)');
}

/// Writes an ICO containing [frames] as PNG-compressed images.
///
/// Windows Vista and later read PNG payloads inside ICO files, which keeps the
/// 256x256 frame small; `encodeIco` from package:image only supports a single
/// image, hence the container being assembled here.
List<int> _encodeMultiImageIco(List<img.Image> frames) {
  final headerSize = 6 + frames.length * 16;
  final payloads = <List<int>>[
    for (final frame in frames) img.encodePng(frame),
  ];

  final bytes = <int>[];
  void u16(int v) => bytes..add(v & 0xFF)..add((v >> 8) & 0xFF);
  void u32(int v) => bytes
    ..add(v & 0xFF)
    ..add((v >> 8) & 0xFF)
    ..add((v >> 16) & 0xFF)
    ..add((v >> 24) & 0xFF);

  u16(0); // reserved
  u16(1); // type: 1 = icon
  u16(frames.length);

  var offset = headerSize;
  for (var i = 0; i < frames.length; i++) {
    final size = frames[i].width;
    // Each directory entry is 16 bytes: width, height, colour count, reserved,
    // planes (u16), bit count (u16), payload size (u32), payload offset (u32).
    // 256 is encoded as 0.
    bytes
      ..add(size >= 256 ? 0 : size)
      ..add(size >= 256 ? 0 : size)
      ..add(0) // palette colour count
      ..add(0); // reserved
    u16(1); // colour planes
    u16(32); // bits per pixel
    u32(payloads[i].length);
    u32(offset);
    offset += payloads[i].length;
  }

  for (final payload in payloads) {
    bytes.addAll(payload);
  }
  return bytes;
}
