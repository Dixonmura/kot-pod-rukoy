import 'languages/localization.dart';

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

class CopyTextButton extends StatefulWidget {
  const CopyTextButton({super.key, required this.text, required this.tooltip});

  final String text;
  final String tooltip;

  @override
  State<CopyTextButton> createState() => _CopyTextButtonState();
}

class _CopyTextButtonState extends State<CopyTextButton> {
  Timer? _feedback;
  bool _copied = false;

  Future<void> _copy() async {
    if (!await copyPlainText(context, widget.text) || !mounted) return;
    _feedback?.cancel();
    setState(() => _copied = true);
    _feedback = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  void dispose() {
    _feedback?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: _copied ? context.tr('Copied') : widget.tooltip,
    onPressed: widget.text.isEmpty ? null : _copy,
    icon: Icon(_copied ? Icons.check : Icons.content_copy_outlined, size: 18),
  );
}

Future<bool> copyPlainText(BuildContext context, String text) async {
  try {
    await Clipboard.setData(ClipboardData(text: text));
    return true;
  } on PlatformException {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.tr('Could not copy'))));
    }
    return false;
  }
}
