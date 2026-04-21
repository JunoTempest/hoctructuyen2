// lib/features/classroom/presentation/widgets/video_tile_web_view.dart
// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

@JS('document.createElement')
external JSObject _jsCreateEl(JSString tag);

@JS('document.getElementById')
external JSObject? _jsGetById(JSString id);

extension _El on JSObject {
  @JS('setAttribute') external void setAttribute(JSString k, JSString v);
  @JS('appendChild')  external void appendChild(JSObject child);
  @JS('style')        external JSObject get style;
}
extension _St on JSObject {
  @JS('setProperty') external void setProperty(JSString p, JSString v);
}

// Không dùng registry — Agora JS tìm div theo id trực tiếp trong DOM
// Factory tạo div và GẮN VÀO DOCUMENT BODY trước, sau đó HtmlElementView
// sẽ adopt (move) element đó vào đúng chỗ
final Map<String, dynamic> agoraElementRegistry = {};

class AgoraWebVideoView extends StatefulWidget {
  const AgoraWebVideoView({super.key, required this.viewId});
  final String viewId;

  @override
  State<AgoraWebVideoView> createState() => _S();
}

class _S extends State<AgoraWebVideoView> {
  static final _done = <String>{};

  @override
  void initState() {
    super.initState();
    final key = 'agora-pv-${widget.viewId}';
    if (_done.contains(key)) return;
    _done.add(key);

    ui_web.platformViewRegistry.registerViewFactory(key, (_) {
      // Kiểm tra xem Agora đã tạo div chưa (do track.play() gọi trước)
      final existing = _jsGetById(widget.viewId.toJS);
      if (existing != null) {
        // Agora đã tạo div rồi — style lại cho đúng kích thước
        existing.style.setProperty('width'.toJS,    '100%'.toJS);
        existing.style.setProperty('height'.toJS,   '100%'.toJS);
        existing.style.setProperty('position'.toJS, 'relative'.toJS);
        return existing;
      }
      // Agora chưa tạo — tạo div với đúng id để Agora sẽ tìm thấy sau
      final div = _jsCreateEl('div'.toJS);
      div.setAttribute('id'.toJS, widget.viewId.toJS);
      div.style.setProperty('width'.toJS,    '100%'.toJS);
      div.style.setProperty('height'.toJS,   '100%'.toJS);
      div.style.setProperty('background'.toJS, '#1e293b'.toJS);
      div.style.setProperty('overflow'.toJS, 'hidden'.toJS);
      return div;
    });
  }

  @override
  Widget build(BuildContext context) =>
      HtmlElementView(viewType: 'agora-pv-${widget.viewId}');
}
