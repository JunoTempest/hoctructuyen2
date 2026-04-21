// _file_picker_helper_web.dart  (web implementation)
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;
import 'package:file_picker/file_picker.dart';

extension type _FPHandle._(JSObject _) implements JSObject {
  external JSPromise<web.File> getFile();
}
@JS('window.showOpenFilePicker')
external JSPromise<JSArray<_FPHandle>> _jsShowFilePicker(JSObject opts);

Future<({Uint8List bytes, String name})?> pickFileForUpload(
    List<String> exts) async {
  if (!kIsWeb) {
    final r = await FilePicker.platform.pickFiles(
        type: FileType.custom, allowedExtensions: exts, withData: true);
    if (r == null || r.files.isEmpty || r.files.first.bytes == null) return null;
    return (bytes: r.files.first.bytes!, name: r.files.first.name);
  }
  try {
    final accepts = exts.map((e) => '.$e').toList();
    final handles = await _jsShowFilePicker({
      'multiple': false,
      'types': [{'description': 'Files',
        'accept': {'application/octet-stream': accepts}.jsify()}.jsify()],
    }.jsify() as JSObject).toDart;
    if (handles.length == 0) return null;
    final file = await handles[0].getFile().toDart;
    final buf  = await file.arrayBuffer().toDart;
    return (bytes: buf.toDart.asUint8List(), name: file.name);
  } catch (_) { return null; }
}