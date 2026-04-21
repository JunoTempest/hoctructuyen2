// lib/features/classroom/presentation/widgets/doc_viewer_widget_stub.dart
// Stub cho mobile — class rỗng để compiler không báo lỗi undefined
// KHÔNG BAO GIỜ được gọi thực sự vì kIsWeb = false trên mobile

import 'package:flutter/material.dart';

class PdfJsViewerWeb extends StatelessWidget {
  const PdfJsViewerWeb({
    super.key,
    required this.url,
    required this.page,
    required this.scale,
    this.onTotalPages,
  });
  final String url;
  final int page;
  final double scale;
  final ValueChanged<int>? onTotalPages;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class PptxViewerWeb extends StatelessWidget {
  const PptxViewerWeb({
    super.key,
    required this.downloadUrl,
    required this.page,
    this.onTotalSlides,
  });
  final String downloadUrl;
  final int page;
  final ValueChanged<int>? onTotalSlides;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
