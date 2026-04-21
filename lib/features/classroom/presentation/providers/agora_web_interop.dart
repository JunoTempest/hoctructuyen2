// lib/features/classroom/presentation/providers/agora_web_interop.dart
// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:async';
import 'dart:js_interop';
import 'package:flutter/foundation.dart';

import '../widgets/video_tile_web_view.dart'
    if (dart.library.io) '../widgets/video_tile_web_view_stub.dart';

extension type _JsTrack._(JSObject _) implements JSObject {
  external JSPromise setMuted(JSBoolean muted);
  external void stop();
  external void close();
  external void play(JSString divId); // Truyền id string — Agora tự tìm div
}

extension type _JsClient._(JSObject _) implements JSObject {
  external JSPromise join(JSString appId, JSString channel, JSAny? token, JSNumber uid);
  external JSPromise leave();
  external JSPromise publish(JSArray<JSObject> tracks);
  external JSPromise unpublish(JSArray<JSObject> tracks);
  external JSPromise subscribe(JSObject user, JSString mediaType);
  external void on(JSString event, JSFunction handler);
}

extension type _JsRemoteUser._(JSObject _) implements JSObject {
  external JSAny? get uid;
  external JSObject? get videoTrack;
}

extension type _JsUser._(JSObject _) implements JSObject {
  external JSAny? get uid;
}

@JS('AgoraRTC.createClient')
external JSObject _jsCreateClient(JSObject config);

@JS('AgoraRTC.createMicrophoneAudioTrack')
external JSPromise _jsCreateMicTrack();

@JS('AgoraRTC.createCameraVideoTrack')
external JSPromise _jsCreateCamTrack();

@JS('AgoraRTC.createScreenVideoTrack')
external JSPromise _jsCreateScreenTrack(JSObject config);

@JS('document.getElementById')
external JSObject? _jsGetById(JSString id);

class AgoraWebInterop {
  static _JsTrack? _micTrack;
  static _JsTrack? _camTrack;
  static _JsTrack? _screenTrack;

  static dynamic createClient(String appId) =>
      _jsCreateClient({'mode': 'rtc', 'codec': 'vp8'}.jsify()! as JSObject);

  // Retry play vào div theo id — chờ HtmlElementView tạo div xong
  static Future<void> _playById(_JsTrack track, String divId) async {
    for (var i = 0; i < 20; i++) {
      if (_jsGetById(divId.toJS) != null) {
        track.play(divId.toJS);
        debugPrint('[AgoraJS] ✅ play $divId (try ${i+1})');
        return;
      }
      debugPrint('[AgoraJS] waiting div #$divId (${i+1}/20)');
      await Future.delayed(const Duration(milliseconds: 200));
    }
    // Last resort: play anyway, Agora sẽ tự tạo div mới
    track.play(divId.toJS);
    debugPrint('[AgoraJS] ⚠️ force play $divId');
  }

  static void onUserPublished(dynamic client) {
    _JsClient._(client as JSObject).on('user-published'.toJS,
      ((JSObject user, JSString mediaType) {
        _handlePublished(client, user, mediaType);
      }).toJS,
    );
  }

  static void _handlePublished(dynamic client, JSObject user, JSString mediaType) {
    final uid = _uid(_JsUser._(user));
    final type = mediaType.toDart;
    _JsClient._(client as JSObject).subscribe(user, mediaType).toDart
      .then((_) {
        if (type == 'video') {
          final track = _JsRemoteUser._(user).videoTrack;
          if (track != null) {
            _playById(_JsTrack._(track), 'agora-remote-$uid').ignore();
          }
        }
      })
      .catchError((e) { debugPrint('[AgoraJS] subscribe err: $e'); return null; });
  }

  static void onUserJoined(dynamic client, void Function(int) cb) {
    _JsClient._(client as JSObject).on('user-joined'.toJS,
      ((JSObject u) { cb(_uid(_JsUser._(u))); }).toJS);
  }

  static void onUserLeft(dynamic client, void Function(int) cb) {
    _JsClient._(client as JSObject).on('user-left'.toJS,
      ((JSObject u) { cb(_uid(_JsUser._(u))); }).toJS);
  }

  static int _uid(_JsUser u) {
    try {
      final d = u.uid?.dartify();
      if (d is num) return d.toInt();
      if (d is String) return int.tryParse(d) ?? 0;
    } catch (_) {}
    return 0;
  }

  static Future<void> join({
    required dynamic client,
    required String appId,
    required String channelName,
    required String? token,
    required int uid,
  }) async {
    await _JsClient._(client as JSObject)
        .join(appId.toJS, channelName.toJS, token?.toJS, uid.toDouble().toJS)
        .toDart;
    debugPrint('[AgoraJS] ✅ joined channel=$channelName uid=$uid');
  }

  static Future<void> publishLocalTracks(dynamic client) async {
    final c = _JsClient._(client as JSObject);
    try {
      _micTrack = _JsTrack._((await _jsCreateMicTrack().toDart) as JSObject);
      debugPrint('[AgoraJS] mic OK');
    } catch (e) { debugPrint('[AgoraJS] mic fail: $e'); }
    try {
      _camTrack = _JsTrack._((await _jsCreateCamTrack().toDart) as JSObject);
      debugPrint('[AgoraJS] cam OK');
    } catch (e) { debugPrint('[AgoraJS] cam fail: $e'); }

    final tracks = <JSObject>[
      if (_micTrack != null) _micTrack!,
      if (_camTrack != null) _camTrack!,
    ];
    if (tracks.isNotEmpty) {
      await c.publish(tracks.toJS).toDart;
      debugPrint('[AgoraJS] published');
    }
    // Play local cam — retry cho đến khi HtmlElementView tạo div #agora-local
    if (_camTrack != null) _playById(_camTrack!, 'agora-local').ignore();
  }

  static void muteLocalVideo(dynamic c, bool m) => _camTrack?.setMuted(m.toJS);
  static void muteLocalAudio(dynamic c, bool m) => _micTrack?.setMuted(m.toJS);

  static Future<void> startScreenShare(dynamic client) async {
    _screenTrack = _JsTrack._(
        (await _jsCreateScreenTrack({}.jsify()! as JSObject).toDart) as JSObject);
    await _JsClient._(client as JSObject).publish([_screenTrack!].toJS).toDart;
  }

  static void stopScreenShare(dynamic client) {
    if (_screenTrack == null) return;
    _JsClient._(client as JSObject).unpublish([_screenTrack!].toJS);
    _screenTrack!.stop(); _screenTrack!.close(); _screenTrack = null;
  }

  static Future<void> leave(dynamic client) async {
    try {
      _micTrack?.stop(); _micTrack?.close(); _micTrack = null;
      _camTrack?.stop(); _camTrack?.close(); _camTrack = null;
      _screenTrack?.stop(); _screenTrack?.close(); _screenTrack = null;
      await _JsClient._(client as JSObject).leave().toDart;
    } catch (e) { debugPrint('[AgoraJS] leave err: $e'); }
  }
}
