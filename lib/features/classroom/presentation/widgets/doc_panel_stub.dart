// lib/features/classroom/presentation/widgets/doc_panel_stub.dart
// Stub cho mobile/desktop — functions và classes rỗng
// KHÔNG BAO GIỜ được gọi thực sự vì tất cả web code đã guard bằng kIsWeb

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

// Mobile: dùng FilePicker bình thường
Future<({Uint8List bytes, String name})?> pickDocFileWeb() async {
  final r = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf','png','jpg','jpeg','pptx','docx'],
      withData: true);
  if (r == null || r.files.isEmpty || r.files.first.bytes == null) return null;
  return (bytes: r.files.first.bytes!, name: r.files.first.name);
}

// Stub — không bao giờ được gọi trên mobile (kIsWeb = false)
Widget buildOfficeEmbedWeb(String docId, String downloadUrl) =>
    const SizedBox.shrink();

class DocPanelPdfViewer extends StatelessWidget {
  const DocPanelPdfViewer({
    super.key, this.url, this.bytes,
    required this.page,
    required this.onTotalPages,
  });
  final String? url;
  final Uint8List? bytes;
  final int page;
  final ValueChanged<int> onTotalPages;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}