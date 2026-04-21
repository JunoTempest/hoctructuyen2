// lib/features/classroom/presentation/widgets/video_tile_web_view_stub.dart
import 'package:flutter/material.dart';

final Map<String, dynamic> agoraElementRegistry = {};

class AgoraWebVideoView extends StatelessWidget {
  const AgoraWebVideoView({super.key, required this.viewId});
  final String viewId;
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
