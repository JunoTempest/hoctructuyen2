// lib/features/classroom/presentation/providers/classroom_provider.dart

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../data/repositories/classroom_repository_impl.dart';
import '../../domain/repositories/classroom_repository.dart';
import '../../domain/usecases/classroom_usecases.dart';

part 'classroom_provider.freezed.dart';
part 'classroom_provider.g.dart';

@Riverpod(keepAlive: true)
ClassroomRepository classroomRepository(Ref ref) =>
    ClassroomRepositoryImpl(ref.read(firebaseFirestoreProvider));
@riverpod
WatchStrokesUseCase watchStrokesUseCase(Ref ref) =>
    WatchStrokesUseCase(ref.read(classroomRepositoryProvider));
@riverpod
AddStrokeUseCase addStrokeUseCase(Ref ref) =>
    AddStrokeUseCase(ref.read(classroomRepositoryProvider));
@riverpod
ClearBoardUseCase clearBoardUseCase(Ref ref) =>
    ClearBoardUseCase(ref.read(classroomRepositoryProvider));
@riverpod
UpdateSessionStatusUseCase updateSessionStatusUseCase(Ref ref) =>
    UpdateSessionStatusUseCase(ref.read(classroomRepositoryProvider));

@freezed
sealed class AgoraState with _$AgoraState {
  const factory AgoraState.idle()    = AgoraIdle;
  const factory AgoraState.joining() = AgoraJoining;
  const factory AgoraState.connected({
    required int localUid,
    required List<int> remoteUids,
    @Default(false) bool localVideoMuted,
    @Default(false) bool localAudioMuted,
  }) = AgoraConnected;
  const factory AgoraState.error(String message) = AgoraError;
  const factory AgoraState.ended()               = AgoraEnded;
}

@Riverpod(keepAlive: true)
class ClassroomSession extends _$ClassroomSession {
  @override
  _SessionMeta build() => const _SessionMeta();
  void setStudentCanDraw(bool v) => state = state.copyWith(studentCanDraw: v);
  void toggleStudentDraw() => state = state.copyWith(studentCanDraw: !state.studentCanDraw);
  void setScreenSharing(bool v) => state = state.copyWith(isScreenSharing: v);
  void reset() => state = const _SessionMeta();

  // Sync tab/doc từ GV: lưu Firestore để HS follow
  Future<void> syncTeacherView(
      FirebaseFirestore db, String sessionId, {
        required int tab,
        String? docId,
        int? docPage,
        double? docZoom,
        double? docScroll,
      }) async {
    state = state.copyWith(
      syncTab: tab,
      syncDocId: docId,
      syncDocPage: docPage ?? state.syncDocPage,
      syncDocZoom: docZoom ?? state.syncDocZoom,
      syncDocScroll: docScroll ?? state.syncDocScroll,
    );
    try {
      await db.collection('sessions').doc(sessionId).set({
        'teacherView': {
          'tab':       tab,
          'docId':     docId,
          'docPage':   docPage   ?? state.syncDocPage,
          'docZoom':   docZoom   ?? state.syncDocZoom,
          'docScroll': docScroll ?? state.syncDocScroll,
        }
      }, SetOptions(merge: true));
    } catch (e) { debugPrint('[Session] syncTeacherView: $e'); }
  }

  void applyTeacherView(Map<String, dynamic> view) {
    final tab    = view['tab']       as int?    ?? 0;
    final docId  = view['docId']     as String?;
    final page   = view['docPage']   as int?    ?? 0;
    final zoom   = (view['docZoom']  as num?)?.toDouble() ?? 1.0;
    final scroll = (view['docScroll'] as num?)?.toDouble() ?? 0.0;
    state = state.copyWith(
      syncTab: tab, syncDocId: docId,
      syncDocPage: page, syncDocZoom: zoom, syncDocScroll: scroll,
    );
  }

  /// Sync studentCanDraw lên Firestore để học sinh nhận được
  Future<void> syncStudentCanDraw(
      FirebaseFirestore db, String sessionId, bool canDraw) async {
    state = state.copyWith(studentCanDraw: canDraw);
    try {
      await db.collection('sessions').doc(sessionId)
          .set({'studentCanDraw': canDraw}, SetOptions(merge: true));
      debugPrint('[Session] studentCanDraw=$canDraw synced');
    } catch (e) { debugPrint('[Session] sync error: $e'); }
  }
}

class _SessionMeta {
  const _SessionMeta({
    this.studentCanDraw = false,
    this.isScreenSharing = false,
    this.syncTab = 0,
    this.syncDocId,
    this.syncDocPage = 0,
    this.syncDocZoom = 1.0,
    this.syncDocScroll = 0.0,
  });
  final bool   studentCanDraw, isScreenSharing;
  final int    syncTab, syncDocPage;
  final double syncDocZoom;
  final double syncDocScroll;
  final String? syncDocId;

  _SessionMeta copyWith({
    bool? studentCanDraw, bool? isScreenSharing,
    int? syncTab, String? syncDocId, int? syncDocPage,
    double? syncDocZoom, double? syncDocScroll,
  }) => _SessionMeta(
    studentCanDraw:  studentCanDraw  ?? this.studentCanDraw,
    isScreenSharing: isScreenSharing ?? this.isScreenSharing,
    syncTab:         syncTab         ?? this.syncTab,
    syncDocId:       syncDocId       ?? this.syncDocId,
    syncDocPage:     syncDocPage     ?? this.syncDocPage,
    syncDocZoom:     syncDocZoom     ?? this.syncDocZoom,
    syncDocScroll:   syncDocScroll   ?? this.syncDocScroll,
  );
}

@Riverpod(keepAlive: true)
class ClassroomViewModel extends _$ClassroomViewModel {
  RtcEngine? _engine;
  String _channelName = '';
  int    _localUid    = 0;

  @override
  AgoraState build() => const AgoraState.idle();

  Future<void> joinRoom({
    required String channelName,
    required String sessionId,
    required bool   isTeacher,
  }) async {
    _channelName = channelName;
    state = const AgoraState.joining();
    final base = sessionId.hashCode.abs() % 999000 + 1000;
    _localUid   = isTeacher ? (base * 2) : (base * 2 + 1);

    // Xin quyền camera + mic trên Android/iOS trước khi khởi động Agora
    if (!kIsWeb) {
      final statuses = await [
        Permission.camera,
        Permission.microphone,
      ].request();
      final camOk = statuses[Permission.camera]?.isGranted ?? false;
      final micOk = statuses[Permission.microphone]?.isGranted ?? false;
      debugPrint('[Agora] permissions: camera=$camOk mic=$micOk');
      if (!camOk || !micOk) {
        state = const AgoraState.error(
            'Cần cấp quyền Camera và Microphone để vào lớp học.\n'
                'Vào Cài đặt → Ứng dụng → cấp quyền rồi thử lại.');
        return;
      }
    }

    try {
      _engine = createAgoraRtcEngine();
      await _engine!.initialize(RtcEngineContext(
        appId: AppConstants.agoraAppId,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));
      debugPrint('[Agora] initialized');

      // Cả web lẫn mobile đều cần enableVideo/Audio trước joinChannel
      // iris-web-rtc yêu cầu enableVideo() trước startPreview()
      await _engine!.enableVideo();
      await _engine!.enableAudio();
      if (!kIsWeb) await _engine!.startPreview();

      _engine!.registerEventHandler(RtcEngineEventHandler(
        onJoinChannelSuccess: (connection, elapsed) async {
          debugPrint('[Agora] joined uid=${connection.localUid}');
          state = AgoraState.connected(
            localUid: connection.localUid ?? _localUid,
            remoteUids: const [],
          );
          // Web: gọi startPreview SAU khi joined + AgoraVideoView đã mount
          if (kIsWeb) {
            await Future.delayed(const Duration(milliseconds: 300));
            try {
              await _engine?.startPreview();
              debugPrint('[Agora] web: startPreview OK');
            } catch (e) {
              debugPrint('[Agora] web: startPreview error: $e');
            }
          }
        },
        onUserJoined: (connection, remoteUid, elapsed) {
          final cur = state;
          if (cur is AgoraConnected) {
            state = cur.copyWith(remoteUids: [...cur.remoteUids, remoteUid]);
          }
          debugPrint('[Agora] user joined $remoteUid');
        },
        onUserOffline: (connection, remoteUid, reason) {
          final cur = state;
          if (cur is AgoraConnected) {
            state = cur.copyWith(
                remoteUids: cur.remoteUids.where((id) => id != remoteUid).toList());
          }
        },
        onError: (err, msg) {
          debugPrint('[Agora] err ${err.index} $msg');
          const minor = {-4, -5, 1011};
          if (minor.contains(err.index)) return;
          if ({109, 110, 113, 17, 18}.contains(err.index)) {
            state = AgoraState.error('Lỗi kết nối (${err.index})');
          }
        },
        onConnectionStateChanged: (c, s, r) =>
            debugPrint('[Agora] state=$s reason=$r'),
      ));

      await _engine!.joinChannel(
        token:     AppConstants.agoraCertificate.isEmpty ? '' : '',
        channelId: channelName,
        uid:       _localUid,
        options:   const ChannelMediaOptions(
          clientRoleType:         ClientRoleType.clientRoleBroadcaster,
          channelProfile:         ChannelProfileType.channelProfileCommunication,
          publishCameraTrack:     true,
          publishMicrophoneTrack: true,
        ),
      );
    } catch (e, st) {
      debugPrint('[Agora] ERROR: $e\n$st');
      state = AgoraState.error(e.toString());
      return;
    }
    _writePresence(sessionId, isTeacher).ignore();
    _safeUpdateStatus(sessionId, 'ongoing');
    // HS: lắng nghe thay đổi studentCanDraw từ giáo viên qua Firestore
    if (!isTeacher) {
      _listenStudentDraw(sessionId);
    }
  }

  void _listenStudentDraw(String sessionId) {
    ref.read(firebaseFirestoreProvider)
        .collection('sessions')
        .doc(sessionId)
        .snapshots()
        .listen((snap) {
      if (!snap.exists) return;
      final data = snap.data()!;
      final canDraw = data['studentCanDraw'] as bool? ?? false;
      ref.read(classroomSessionProvider.notifier).setStudentCanDraw(canDraw);
      // Follow teacher tab/doc
      final view = data['teacherView'] as Map<String, dynamic>?;
      if (view != null) {
        ref.read(classroomSessionProvider.notifier).applyTeacherView(view);
      }
      debugPrint('[Session] studentCanDraw=$canDraw');
    });
  }

  Future<void> _writePresence(String sessionId, bool isTeacher) async {
    try {
      await ref.read(firebaseFirestoreProvider)
          .collection('sessions').doc(sessionId)
          .collection('presence').doc(_localUid.toString())
          .set({'uid': _localUid, 'isTeacher': isTeacher, 'joinedAt': FieldValue.serverTimestamp()});
    } catch (e) { debugPrint('[Firestore] presence: $e'); }
  }

  void _safeUpdateStatus(String sessionId, String status) =>
      ref.read(updateSessionStatusUseCaseProvider).call(sessionId, status)
          .catchError((e) => debugPrint('[Firestore] status: $e'));

  Future<void> toggleVideo() async {
    final cur = state;
    if (cur is! AgoraConnected) return;
    final muted = !cur.localVideoMuted;
    try {
      await _engine?.muteLocalVideoStream(muted);
      if (!kIsWeb) await _engine?.enableLocalVideo(!muted);
    } catch (e) { debugPrint('[Agora] toggleVideo: $e'); }
    state = cur.copyWith(localVideoMuted: muted);
  }

  Future<void> toggleAudio() async {
    final cur = state;
    if (cur is! AgoraConnected) return;
    final muted = !cur.localAudioMuted;
    try {
      await _engine?.muteLocalAudioStream(muted);
      if (!kIsWeb) await _engine?.enableLocalAudio(!muted);
    } catch (e) { debugPrint('[Agora] toggleAudio: $e'); }
    state = cur.copyWith(localAudioMuted: muted);
  }

  Future<void> muteRemoteAudio(int uid, bool mute) async =>
      _engine?.muteRemoteAudioStream(uid: uid, mute: mute);

  Future<void> muteRemoteVideo(int uid, bool mute) async =>
      _engine?.muteRemoteVideoStream(uid: uid, mute: mute);

  Future<void> startScreenShare() async {
    try {
      if (kIsWeb) {
        // Web (iris_web): startScreenCapture rồi update options để iris publish screen track
        await _engine?.startScreenCapture(
            const ScreenCaptureParameters2(captureAudio: true, captureVideo: true));
        // Trên web iris_web cần update options SAU khi capture đã sẵn sàng
        await Future.delayed(const Duration(milliseconds: 500));
        await _engine?.updateChannelMediaOptions(const ChannelMediaOptions(
          publishScreenTrack: true,
          publishCameraTrack: false,
          publishMicrophoneTrack: true,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
        ));
      } else {
        // Mobile
        await _engine?.startScreenCapture(
            const ScreenCaptureParameters2(captureAudio: true, captureVideo: true));
        await _engine?.updateChannelMediaOptions(const ChannelMediaOptions(
          publishScreenTrack: true,
          publishCameraTrack: false,
          publishMicrophoneTrack: true,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
          channelProfile: ChannelProfileType.channelProfileCommunication,
        ));
      }
      ref.read(classroomSessionProvider.notifier).setScreenSharing(true);
      debugPrint('[Agora] screen share started');
    } catch (e) {
      debugPrint('[Agora] startScreen error: $e');
      ref.read(classroomSessionProvider.notifier).setScreenSharing(false);
    }
  }

  Future<void> stopScreenShare() async {
    try {
      // Khôi phục camera TRƯỚC khi stop để tránh mất track
      await _engine?.updateChannelMediaOptions(const ChannelMediaOptions(
        publishScreenTrack: false,
        publishCameraTrack: true,
        publishMicrophoneTrack: true,
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        channelProfile: ChannelProfileType.channelProfileCommunication,
      ));
      await _engine?.stopScreenCapture();

      // Web: re-enable video sau khi stop để camera render lại trong AgoraVideoView
      if (kIsWeb) {
        await Future.delayed(const Duration(milliseconds: 500));
        await _engine?.enableVideo();
        await Future.delayed(const Duration(milliseconds: 300));
        await _engine?.startPreview();
        debugPrint('[Agora] web: camera restored after screen share');
      }
      debugPrint('[Agora] screen share stopped');
    } catch (e) { debugPrint('[Agora] stopScreen: $e'); }
    ref.read(classroomSessionProvider.notifier).setScreenSharing(false);
  }

  Future<void> leaveRoom(String sessionId, {bool endSession = true}) async {
    try {
      await _engine?.leaveChannel();
      await _engine?.release();
    } catch (e) { debugPrint('[Agora] leave: $e'); }
    _engine = null;
    ref.read(classroomSessionProvider.notifier).reset();
    // endSession=true → completed (trigger payout Cloud Function tự động)
    // endSession=false → ongoing (GV rời tạm, vào lại được)
    _safeUpdateStatus(sessionId, endSession ? 'completed' : 'ongoing');
    state = const AgoraState.ended();
  }

  RtcEngine? get engine      => _engine;
  String     get channelName => _channelName;
  int        get localUid    => _localUid;
}