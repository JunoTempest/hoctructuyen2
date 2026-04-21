// _file_picker_helper_stub.dart  (mobile/desktop implementation)
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';

Future<({Uint8List bytes, String name})?> pickFileForUpload(
    List<String> exts) async {
  final r = await FilePicker.platform.pickFiles(
      type: FileType.custom, allowedExtensions: exts, withData: true);
  if (r == null || r.files.isEmpty || r.files.first.bytes == null) return null;
  return (bytes: r.files.first.bytes!, name: r.files.first.name);
}