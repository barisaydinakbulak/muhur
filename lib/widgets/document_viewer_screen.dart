import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/generated/app_localizations.dart';

/// Ürün detayındaki görsel (fotoğraf) belge önizlemesine dokununca açılan
/// tam ekran görüntüleyici — [InteractiveViewer] ile pinch-to-zoom.
/// PDF akışı (aç/paylaş) buna dokunmaz, ayrı kalır.
class DocumentViewerScreen extends StatelessWidget {
  final Uint8List bytes;

  const DocumentViewerScreen({super.key, required this.bytes});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(AppLocalizations.of(context).documentViewerTitle),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 5,
          child: Image.memory(bytes, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

/// [DocumentViewerScreen]'i tam ekran modal olarak açar.
Future<void> showDocumentViewer(BuildContext context, Uint8List bytes) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => DocumentViewerScreen(bytes: bytes),
    ),
  );
}
