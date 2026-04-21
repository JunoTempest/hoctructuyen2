// lib/features/classroom/presentation/widgets/video_tile_web_view.dart
// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:js_interop';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';

@JS('document.createElement')
external JSObject _createElement(JSString tag);

extension _El on JSObject {
  @JS('style') external JSObject get style;
}
extension _Style on JSObject {
  @JS('setProperty') external void setProperty(JSString p, JSString v);
}

// Global registry — agora_web_interop.dart import file này để đọc element
final Map<String, JSObject> agoraElementRegistry = {};

class AgoraWebVideoView extends StatefulWidget {
  const AgoraWebVideoView({super.key, required this.viewId});
  final String viewId;

  @override
  State<AgoraWebVideoView> createState() => _State();
}

class _State extends State<AgoraWebVideoView> {
  static final _registered = <String>{};
  late final String _key;

  @override
  void initState() {
    super.initState();
    _key = 'agora-pv-${widget.viewId}';
    if (_registered.contains(_key)) return;
    _registered.add(_key);

    ui_web.platformViewRegistry.registerViewFactory(_key, (int id) {
      final div = _createElement('div'.toJS);
      div.style.setProperty('width'.toJS,    '100%'.toJS);
      div.style.setProperty('height'.toJS,   '100%'.toJS);
      div.style.setProperty('overflow'.toJS, 'hidden'.toJS);
      div.style.setProperty('position'.toJS, 'relative'.toJS);
      div.style.setProperty('background'.toJS, '#1e293b'.toJS);
      agoraElementRegistry[widget.viewId] = div;
      return div;
    });
  }

  @override
  Widget build(BuildContext context) => HtmlElementView(viewType: _key);
}