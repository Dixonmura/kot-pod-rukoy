import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as im;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'catalog.dart';

class MethodPdf {
  MethodPdf(
    Iterable<MethodCard> methods, {
    required this.title,
    required this.exampleLabel,
    required this.outputLabel,
    required this.documentationLabel,
    required this.documentationDirection,
  }) {
    for (final method in methods) {
      _addMethod(method);
    }
  }

  static const pageFormat = PdfPageFormat.a4;
  static final width = pageFormat.width;
  static final height = pageFormat.height;
  static const _margin = 38.0;
  static final _bodyWidth = width - 2 * _margin;
  static const _top = 70.0;
  static final _bottom = height - 49;

  static const _ink = Color(0xff23243a);
  static const _accent = Color(0xff4c4274);
  static const _rule = Color(0xffd8d7e5);
  static const _codeFill = Color(0xfff2f1f8);
  static const _sans = 'sans-serif';

  static const _caption = TextStyle(
    fontFamily: _sans,
    color: _accent,
    fontSize: 9,
    fontWeight: FontWeight.w600,
  );
  static const _headline = TextStyle(
    fontFamily: _sans,
    color: _ink,
    fontSize: 17,
    fontWeight: FontWeight.w700,
    height: 1.2,
  );
  static const _prose = TextStyle(
    fontFamily: _sans,
    color: _ink,
    fontSize: 10.5,
    height: 1.4,
  );
  static const _summary = TextStyle(
    fontFamily: _sans,
    color: _ink,
    fontSize: 10.5,
    fontWeight: FontWeight.w600,
    height: 1.35,
  );
  static const _code = TextStyle(
    color: _ink,
    fontSize: 9.5,
    height: 1.36,
    fontFamily: 'Consolas',
    fontFamilyFallback: ['monospace'],
  );

  final String title;
  final String exampleLabel;
  final String outputLabel;
  final String documentationLabel;
  final TextDirection documentationDirection;

  final _pages = <List<_TextSlice>>[[]];
  final _bodyText = <TextPainter>[];
  double _cursor = _top;

  int get pageCount => _pages.length;

  void _addMethod(MethodCard method) {
    if (_cursor > _bottom - 110) _nextPage();
    _addText(method.language.label, _caption, spacing: 3);
    _addText(method.qualifiedName, _headline, spacing: 7);
    _addText(method.signature, _code, panel: true, spacing: 9);
    _addText(method.summary, _summary, direction: documentationDirection);
    _addText(
      method.detail,
      _prose,
      direction: documentationDirection,
      spacing: 9,
    );

    _addText(
      exampleLabel,
      _caption,
      direction: documentationDirection,
      spacing: 3,
    );
    _addText(method.example, _code, panel: true);
    if (method.output.isNotEmpty) {
      _addText(
        outputLabel,
        _caption,
        direction: documentationDirection,
        spacing: 3,
      );
      _addText(method.output, _code, panel: true);
    }

    final source = method.documentation;
    _addText(
      documentationLabel,
      _caption,
      direction: documentationDirection,
      spacing: 3,
    );
    _addText(
      source.toString(),
      _prose.copyWith(color: _accent, decoration: TextDecoration.underline),
      anchor: source,
      spacing: 17,
    );
  }

  void _nextPage() {
    _pages.add([]);
    _cursor = _top;
  }

  void _addText(
    String value,
    TextStyle style, {
    TextDirection direction = TextDirection.ltr,
    bool panel = false,
    Uri? anchor,
    double spacing = 6,
  }) {
    if (value.isEmpty) return;
    final inset = panel ? 7.0 : 0.0;
    final painter =
        TextPainter(
          text: TextSpan(text: value, style: style),
          textDirection: direction,
          textWidthBasis: TextWidthBasis.parent,
        )..layout(
          minWidth: _bodyWidth - 2 * inset,
          maxWidth: _bodyWidth - 2 * inset,
        );
    _bodyText.add(painter);

    // End a page on a line boundary, even when one translated block fills it.
    final lineEnds = [
      for (final line in painter.computeLineMetrics())
        (line.baseline + line.descent).ceilToDouble(),
    ];
    var fromLine = 0;
    while (fromLine < lineEnds.length) {
      final start = fromLine == 0 ? 0.0 : lineEnds[fromLine - 1];
      final space = _bottom - _cursor - 2 * inset;
      var toLine = fromLine;
      while (toLine < lineEnds.length && lineEnds[toLine] - start <= space) {
        toLine++;
      }
      if (fromLine == toLine) {
        _nextPage();
        continue;
      }
      final fragmentHeight = lineEnds[toLine - 1] - start + 2 * inset;
      final bounds = Rect.fromLTWH(
        _margin,
        _cursor,
        _bodyWidth,
        fragmentHeight,
      );
      _pages.last.add(
        _TextSlice(
          painter,
          bounds,
          start,
          inset,
          panel ? _codeFill : null,
          anchor,
        ),
      );
      _cursor += fragmentHeight + spacing;
      fromLine = toLine;
      if (fromLine < lineEnds.length) _nextPage();
    }
  }

  void _paintLabel(Canvas canvas, String text, double y, {bool end = false}) {
    final label = TextPainter(
      text: TextSpan(text: text, style: _caption),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: _bodyWidth);
    label.paint(
      canvas,
      Offset(end ? width - _margin - label.width : _margin, y),
    );
    label.dispose();
  }

  void paintPage(Canvas canvas, int index) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = const Color(0xffffffff),
    );
    _paintLabel(canvas, title, 36);
    final line = Paint()
      ..color = _rule
      ..strokeWidth = .7;
    canvas.drawLine(
      const Offset(_margin, 53),
      Offset(width - _margin, 53),
      line,
    );
    for (final block in _pages[index]) {
      block.paint(canvas);
    }
    canvas.drawLine(
      Offset(_margin, height - 38),
      Offset(width - _margin, height - 38),
      line,
    );
    _paintLabel(canvas, 'Dixon Studio', height - 29);
    _paintLabel(canvas, '${index + 1} / $pageCount', height - 29, end: true);
  }

  Future<Uint8List> save() async {
    final document = pw.Document(title: title, creator: 'Dixon Studio');
    // Use Flutter's font fallback and shaping so the result matches the preview
    // for all installed translations, including complex scripts.
    const pixelsPerPoint = 3;
    final rasterWidth = (width * pixelsPerPoint).ceil();
    final rasterHeight = (height * pixelsPerPoint).ceil();
    for (var index = 0; index < pageCount; index++) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(pixelsPerPoint.toDouble());
      paintPage(canvas, index);
      final picture = recorder.endRecording();
      final image = await picture.toImage(rasterWidth, rasterHeight);
      picture.dispose();
      final pixels = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      if (pixels == null) throw StateError('Could not create a PDF page.');
      final encoded = await compute(_encodeSheet, (
        width: rasterWidth,
        height: rasterHeight,
        pixels: pixels,
      ));
      final bitmap = pw.MemoryImage(encoded);
      final blocks = _pages[index];
      document.addPage(
        pw.Page(
          pageFormat: pageFormat,
          margin: pw.EdgeInsets.zero,
          build: (context) => pw.Stack(
            children: [
              pw.Image(
                bitmap,
                width: width,
                height: height,
                fit: pw.BoxFit.fill,
              ),
              for (final block in blocks)
                if (block.anchor case final uri?)
                  pw.Positioned(
                    left: block.bounds.left,
                    top: block.bounds.top,
                    child: pw.UrlLink(
                      destination: uri.toString(),
                      child: pw.SizedBox(
                        width: block.bounds.width,
                        height: block.bounds.height,
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    }
    return document.save();
  }

  void dispose() {
    for (final painter in _bodyText) {
      painter.dispose();
    }
  }
}

Uint8List _encodeSheet(({int width, int height, ByteData pixels}) sheet) {
  final image = im.Image.fromBytes(
    width: sheet.width,
    height: sheet.height,
    bytes: sheet.pixels.buffer,
    bytesOffset: sheet.pixels.offsetInBytes,
    numChannels: 4,
  );
  // Keep one decoded sheet in memory at a time, including large selections.
  return im.encodeJpg(image, quality: 95, chroma: im.JpegChroma.yuv444);
}

class _TextSlice {
  const _TextSlice(
    this.painter,
    this.bounds,
    this.start,
    this.inset,
    this.fill,
    this.anchor,
  );
  final TextPainter painter;
  final Rect bounds;
  final double start;
  final double inset;
  final Color? fill;
  final Uri? anchor;

  void paint(Canvas canvas) {
    if (fill case final color?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bounds, const Radius.circular(3)),
        Paint()..color = color,
      );
    }
    canvas.save();
    canvas.clipRect(bounds.deflate(inset));
    painter.paint(canvas, bounds.topLeft.translate(inset, inset - start));
    canvas.restore();
  }
}
