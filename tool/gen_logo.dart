import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

/// Generates a 512x512 EasyDoc logo PNG matching the provided design:
/// - Black background
/// - Rounded square with blue-to-purple gradient (#48CAE4 → #6C63FF)
/// - White document icon with folded corner
/// - Horizontal lines on document
/// - Pie chart overlay (bottom-right of document)
void main() {
  const size = 512;
  final pixels = Uint8List(size * size * 4);

  _drawBackground(pixels, size);
  _drawRoundedSquare(pixels, size);
  _drawDocument(pixels, size);
  _drawPieChart(pixels, size);

  final png = _encodePng(size, size, pixels);
  File('assets/images/easydoc_logo.png').writeAsBytesSync(png);
  print('✓ EasyDoc logo written to assets/images/easydoc_logo.png');
}

// ─── Drawing helpers ──────────────────────────────────────────────────────────

void _setPixel(Uint8List pixels, int size, int x, int y, int r, int g, int b,
    [int a = 255]) {
  if (x < 0 || x >= size || y < 0 || y >= size) return;
  final i = (y * size + x) * 4;
  // Alpha blend over existing pixel
  final srcA = a / 255.0;
  final dstA = pixels[i + 3] / 255.0;
  final outA = srcA + dstA * (1 - srcA);
  if (outA == 0) return;
  pixels[i] = ((r * srcA + pixels[i] * dstA * (1 - srcA)) / outA).round();
  pixels[i + 1] =
      ((g * srcA + pixels[i + 1] * dstA * (1 - srcA)) / outA).round();
  pixels[i + 2] =
      ((b * srcA + pixels[i + 2] * dstA * (1 - srcA)) / outA).round();
  pixels[i + 3] = (outA * 255).round();
}

void _fillRect(Uint8List pixels, int size, int x1, int y1, int x2, int y2,
    int r, int g, int b,
    [int a = 255]) {
  for (var y = y1; y <= y2; y++) {
    for (var x = x1; x <= x2; x++) {
      _setPixel(pixels, size, x, y, r, g, b, a);
    }
  }
}

/// Draws a filled circle with anti-aliasing
void _fillCircle(Uint8List pixels, int size, double cx, double cy, double radius,
    int r, int g, int b,
    [int a = 255]) {
  final x1 = (cx - radius - 1).floor();
  final x2 = (cx + radius + 1).ceil();
  final y1 = (cy - radius - 1).floor();
  final y2 = (cy + radius + 1).ceil();
  for (var y = y1; y <= y2; y++) {
    for (var x = x1; x <= x2; x++) {
      final dist = sqrt((x - cx) * (x - cx) + (y - cy) * (y - cy));
      final alpha = (1.0 - (dist - radius).clamp(0.0, 1.0)).clamp(0.0, 1.0);
      if (alpha > 0) {
        _setPixel(pixels, size, x, y, r, g, b, (a * alpha).round());
      }
    }
  }
}

/// Draws a filled rounded rectangle
void _fillRoundedRect(Uint8List pixels, int size, int x1, int y1, int x2,
    int y2, int radius, int r, int g, int b,
    [int a = 255]) {
  // Fill center
  _fillRect(pixels, size, x1 + radius, y1, x2 - radius, y2, r, g, b, a);
  _fillRect(pixels, size, x1, y1 + radius, x2, y2 - radius, r, g, b, a);
  // Fill corners
  _fillCircle(pixels, size, x1 + radius.toDouble(), y1 + radius.toDouble(),
      radius.toDouble(), r, g, b, a);
  _fillCircle(pixels, size, x2 - radius.toDouble(), y1 + radius.toDouble(),
      radius.toDouble(), r, g, b, a);
  _fillCircle(pixels, size, x1 + radius.toDouble(), y2 - radius.toDouble(),
      radius.toDouble(), r, g, b, a);
  _fillCircle(pixels, size, x2 - radius.toDouble(), y2 - radius.toDouble(),
      radius.toDouble(), r, g, b, a);
}

/// Draws a gradient rounded rectangle (left=color1, right=color2)
void _fillGradientRoundedRect(
    Uint8List pixels,
    int size,
    int x1,
    int y1,
    int x2,
    int y2,
    int radius,
    List<int> colorTL,
    List<int> colorBR) {
  final w = x2 - x1;
  final h = y2 - y1;
  for (var y = y1; y <= y2; y++) {
    for (var x = x1; x <= x2; x++) {
      // Check if inside rounded rect
      final inRect = _inRoundedRect(x, y, x1, y1, x2, y2, radius);
      if (inRect <= 0) continue;

      // Diagonal gradient (top-left to bottom-right)
      final t = ((x - x1) / w + (y - y1) / h) / 2.0;
      final r = (colorTL[0] + (colorBR[0] - colorTL[0]) * t).round();
      final g = (colorTL[1] + (colorBR[1] - colorTL[1]) * t).round();
      final b = (colorTL[2] + (colorBR[2] - colorTL[2]) * t).round();
      final alpha = (inRect * 255).round();
      _setPixel(pixels, size, x, y, r, g, b, alpha);
    }
  }
}

/// Returns coverage [0..1] for anti-aliased rounded rect
double _inRoundedRect(
    int px, int py, int x1, int y1, int x2, int y2, int radius) {
  // Check corners
  final corners = [
    [x1 + radius, y1 + radius],
    [x2 - radius, y1 + radius],
    [x1 + radius, y2 - radius],
    [x2 - radius, y2 - radius],
  ];
  for (final c in corners) {
    final dx = px - c[0];
    final dy = py - c[1];
    if ((px < x1 + radius || px > x2 - radius) &&
        (py < y1 + radius || py > y2 - radius)) {
      final dist = sqrt(dx * dx + dy * dy);
      return (1.0 - (dist - radius).clamp(0.0, 1.0)).clamp(0.0, 1.0);
    }
  }
  if (px >= x1 && px <= x2 && py >= y1 && py <= y2) return 1.0;
  return 0.0;
}

// ─── Logo layers ──────────────────────────────────────────────────────────────

void _drawBackground(Uint8List pixels, int size) {
  // Pure black background
  _fillRect(pixels, size, 0, 0, size - 1, size - 1, 0, 0, 0);
}

void _drawRoundedSquare(Uint8List pixels, int size) {
  // Outer rounded square: 100..412, radius 80
  // Gradient: top-left #48CAE4 (cyan) → bottom-right #6C63FF (purple)
  _fillGradientRoundedRect(
    pixels, size,
    100, 90, 412, 402, 80,
    [0x48, 0xCA, 0xE4], // #48CAE4 cyan-blue
    [0x6C, 0x63, 0xFF], // #6C63FF purple
  );
}

void _drawDocument(Uint8List pixels, int size) {
  // Dark document body
  _fillRoundedRect(pixels, size, 140, 120, 350, 365, 12, 10, 10, 20);

  // Folded corner (top-right)
  const foldSize = 55;
  const cx = 350;
  const cy = 120;
  for (var y = cy; y <= cy + foldSize; y++) {
    for (var x = cx - foldSize; x <= cx; x++) {
      if (x >= cx - (y - cy)) {
        final t = (x - (cx - foldSize)) / foldSize.toDouble();
        final r = (0xB0 + (0xFF - 0xB0) * t).round();
        final g = (0xD0 + (0xFF - 0xD0) * t).round();
        final b = 0xFF;
        _setPixel(pixels, size, x, y, r, g, b, 220);
      }
    }
  }

  // Document lines (white, rounded)
  final lines = [
    [155, 185, 290, 197],
    [155, 210, 310, 222],
    [155, 235, 280, 247],
  ];
  for (final l in lines) {
    _fillRoundedRect(pixels, size, l[0], l[1], l[2], l[3], 5,
        0xFF, 0xFF, 0xFF, 230);
  }
}

void _drawPieChart(Uint8List pixels, int size) {
  // Pie chart: center at (295, 310), radius 65
  const cx = 295.0;
  const cy = 315.0;
  const r = 65.0;

  // White circle background
  _fillCircle(pixels, size, cx, cy, r, 240, 240, 255, 255);

  // Slices
  _drawPieSlice(pixels, size, cx, cy, r, -90, 144, 0xA8, 0xD8, 0xFF);
  _drawPieSlice(pixels, size, cx, cy, r, 144, 252, 0xC4, 0xB5, 0xFD);
  _drawPieSlice(pixels, size, cx, cy, r, 252, 324, 0xF9, 0xA8, 0xD4);
  _drawPieSlice(pixels, size, cx, cy, r, 324, 360, 0x67, 0xE8, 0xF9);

  // White divider lines
  final angles = [144.0, 252.0, 324.0, 360.0];
  for (final angle in angles) {
    final rad = angle * pi / 180;
    final ex = cx + r * cos(rad);
    final ey = cy + r * sin(rad);
    _drawLine(pixels, size, cx.round(), cy.round(), ex.round(), ey.round(),
        255, 255, 255, 2);
  }

  // White border
  _drawCircleOutline(pixels, size, cx, cy, r, 255, 255, 255, 3);
}

void _drawPieSlice(Uint8List pixels, int size, double cx, double cy,
    double radius, double startDeg, double endDeg, int r, int g, int b) {
  final x1 = (cx - radius - 2).floor();
  final x2 = (cx + radius + 2).ceil();
  final y1 = (cy - radius - 2).floor();
  final y2 = (cy + radius + 2).ceil();

  final startRad = startDeg * pi / 180;
  final endRad = endDeg * pi / 180;

  for (var y = y1; y <= y2; y++) {
    for (var x = x1; x <= x2; x++) {
      final dx = x - cx;
      final dy = y - cy;
      final dist = sqrt(dx * dx + dy * dy);
      if (dist > radius + 1) continue;

      var angle = atan2(dy, dx);
      // Normalize angle to match our degree system
      if (angle < startRad - 0.001 && startRad > pi) angle += 2 * pi;

      final inSlice = _angleInRange(angle, startRad, endRad);
      if (!inSlice) continue;

      final alpha = dist <= radius
          ? 255
          : (1.0 - (dist - radius)).clamp(0.0, 1.0) * 255;
      _setPixel(pixels, size, x, y, r, g, b, alpha.round());
    }
  }
}

bool _angleInRange(double angle, double start, double end) {
  // Normalize to [-pi, pi]
  while (angle < -pi) angle += 2 * pi;
  while (angle > pi) angle -= 2 * pi;
  while (start < -pi) start += 2 * pi;
  while (start > pi) start -= 2 * pi;
  while (end < -pi) end += 2 * pi;
  while (end > pi) end -= 2 * pi;

  if (start <= end) {
    return angle >= start && angle <= end;
  } else {
    return angle >= start || angle <= end;
  }
}

void _drawLine(Uint8List pixels, int size, int x1, int y1, int x2, int y2,
    int r, int g, int b, int thickness) {
  final dx = (x2 - x1).abs();
  final dy = (y2 - y1).abs();
  final steps = max(dx, dy);
  if (steps == 0) return;
  for (var i = 0; i <= steps; i++) {
    final t = i / steps;
    final x = (x1 + (x2 - x1) * t).round();
    final y = (y1 + (y2 - y1) * t).round();
    for (var tx = -thickness ~/ 2; tx <= thickness ~/ 2; tx++) {
      for (var ty = -thickness ~/ 2; ty <= thickness ~/ 2; ty++) {
        _setPixel(pixels, size, x + tx, y + ty, r, g, b);
      }
    }
  }
}

void _drawCircleOutline(Uint8List pixels, int size, double cx, double cy,
    double radius, int r, int g, int b, int thickness) {
  for (var t = 0; t < thickness; t++) {
    final cr = radius - t;
    for (var deg = 0; deg < 360; deg++) {
      final rad = deg * pi / 180;
      final x = (cx + cr * cos(rad)).round();
      final y = (cy + cr * sin(rad)).round();
      _setPixel(pixels, size, x, y, r, g, b);
    }
  }
}

// ─── PNG encoder ─────────────────────────────────────────────────────────────

Uint8List _encodePng(int width, int height, Uint8List rgba) {
  final raw = BytesBuilder();
  raw.add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  _writeChunk(raw, 'IHDR', _buildIhdr(width, height));

  final scanlines = BytesBuilder();
  for (var y = 0; y < height; y++) {
    scanlines.addByte(0);
    for (var x = 0; x < width; x++) {
      final idx = (y * width + x) * 4;
      scanlines.addByte(rgba[idx]);
      scanlines.addByte(rgba[idx + 1]);
      scanlines.addByte(rgba[idx + 2]);
      scanlines.addByte(rgba[idx + 3]);
    }
  }
  _writeChunk(raw, 'IDAT', _zlibDeflate(scanlines.toBytes()));
  _writeChunk(raw, 'IEND', Uint8List(0));
  return raw.toBytes();
}

Uint8List _buildIhdr(int width, int height) {
  final data = ByteData(13);
  data.setUint32(0, width);
  data.setUint32(4, height);
  data.setUint8(8, 8);
  data.setUint8(9, 6);
  data.setUint8(10, 0);
  data.setUint8(11, 0);
  data.setUint8(12, 0);
  return data.buffer.asUint8List();
}

void _writeChunk(BytesBuilder out, String type, Uint8List data) {
  final typeBytes = type.codeUnits;
  final len = ByteData(4)..setUint32(0, data.length);
  out.add(len.buffer.asUint8List());
  out.add(typeBytes);
  out.add(data);
  final crcData = Uint8List(4 + data.length);
  crcData.setAll(0, typeBytes);
  crcData.setAll(4, data);
  final crc = ByteData(4)..setUint32(0, _crc32(crcData));
  out.add(crc.buffer.asUint8List());
}

Uint8List _zlibDeflate(Uint8List data) {
  final out = BytesBuilder();
  out.addByte(0x78);
  out.addByte(0x01);
  const blockSize = 65535;
  var offset = 0;
  while (offset < data.length) {
    final end = (offset + blockSize).clamp(0, data.length);
    final isLast = end == data.length;
    final len = end - offset;
    out.addByte(isLast ? 0x01 : 0x00);
    out.addByte(len & 0xFF);
    out.addByte((len >> 8) & 0xFF);
    out.addByte((~len) & 0xFF);
    out.addByte(((~len) >> 8) & 0xFF);
    out.add(data.sublist(offset, end));
    offset = end;
  }
  var s1 = 1, s2 = 0;
  for (final b in data) {
    s1 = (s1 + b) % 65521;
    s2 = (s2 + s1) % 65521;
  }
  final adler = ByteData(4)..setUint32(0, (s2 << 16) | s1);
  out.add(adler.buffer.asUint8List());
  return out.toBytes();
}

int _crc32(Uint8List data) {
  var crc = 0xFFFFFFFF;
  for (final b in data) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >> 1) ^ 0xEDB88320 : crc >> 1;
    }
  }
  return crc ^ 0xFFFFFFFF;
}
