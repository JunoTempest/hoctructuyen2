import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../services/notification_service.dart';
import 'firebase_providers.dart';

part 'notification_providers.g.dart';

@Riverpod(keepAlive: true)
NotificationService notificationService(Ref ref) =>
    NotificationService(ref.read(firebaseFirestoreProvider));
