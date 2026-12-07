import 'dart:io';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'catalog.dart';
import 'languages/localization.dart';
import 'method_pdf.dart';
import 'native_docs.dart';

Future<void> previewMethodPdf(
  BuildContext context,
  List<MethodCard> methods,
) async {
  if (methods.isEmpty) return;
  final document = MethodPdf(
    methods,
    title: '${context.displayName} · ${context.tr('Method cards')}',
    exampleLabel: context.docTr('Example'),
    outputLabel: context.docTr('Output'),
    documentationLabel: context.docTr('Official documentation'),
    documentationDirection: context.documentationDirection,
  );
  final suffix = methods.length == 1
      ? methods.single.id.replaceAll(RegExp('[^a-zA-Z0-9.-]'), '-')
      : 'cards';
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (context) => _MethodPdfPreview(
        document: document,
        fileName: 'kot-pod-rukoy-$suffix.pdf',
      ),
    ),
  );
}

class _MethodPdfPreview extends StatefulWidget {
  const _MethodPdfPreview({required this.document, required this.fileName});
  final MethodPdf document;
  final String fileName;

  @override
  State<_MethodPdfPreview> createState() => _MethodPdfPreviewState();
}

class _MethodPdfPreviewState extends State<_MethodPdfPreview> {
  bool _saving = false;
  Uint8List? _bytes;

  @override
  void dispose() {
    if (!_saving) widget.document.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final bytes = _bytes ??= await widget.document.save();
      if (!mounted) return;
      final bool saved;
      if (Platform.isAndroid) {
        saved =
            await nativeSystem.invokeMethod<bool>('savePdf', {
              'name': widget.fileName,
              'bytes': bytes,
            }) ??
            false;
      } else {
        final target = await getSaveLocation(
          acceptedTypeGroups: const [
            XTypeGroup(label: 'PDF', extensions: ['pdf']),
          ],
          suggestedName: widget.fileName,
        );
        saved = target != null;
        if (target != null) {
          await XFile.fromData(
            bytes,
            mimeType: 'application/pdf',
          ).saveTo(target.path);
        }
      }
      if (saved && mounted) _notice('PDF saved');
    } on Exception {
      if (mounted) _notice('Could not save the PDF');
    } on StateError {
      if (mounted) _notice('Could not save the PDF');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      } else {
        widget.document.dispose();
      }
    }
  }

  void _notice(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr(message))));

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: Text(context.tr('PDF preview'))),
      body: SafeArea(
        top: false,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          itemCount: widget.document.pageCount,
          itemBuilder: (context, index) => Padding(
            padding: const EdgeInsets.only(bottom: 13),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: AspectRatio(
                  aspectRatio: MethodPdf.width / MethodPdf.height,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _SheetPainter(widget.document, index),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Center(
          heightFactor: 1,
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox.square(
                    dimension: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_alt_outlined),
            label: Text(context.tr('Save PDF')),
          ),
        ),
      ),
    ),
  );
}

class _SheetPainter extends CustomPainter {
  const _SheetPainter(this.document, this.index);
  final MethodPdf document;
  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final zoom = math.min(
      size.width / MethodPdf.width,
      size.height / MethodPdf.height,
    );
    canvas.save();
    canvas.scale(zoom);
    document.paintPage(canvas, index);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SheetPainter oldDelegate) =>
      document != oldDelegate.document || index != oldDelegate.index;
}
