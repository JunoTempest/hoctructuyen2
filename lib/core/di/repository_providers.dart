import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/courses/data/repositories/course_repository_impl.dart';
import '../../features/courses/domain/repositories/course_repository.dart';
import '../../features/payment/data/repositories/payment_repository_impl.dart';
import '../../features/payment/domain/repositories/payment_repository.dart';
import 'firebase_providers.dart';
import 'notification_providers.dart';

part 'repository_providers.g.dart';

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) => AuthRepositoryImpl(
      firebaseAuth: ref.read(firebaseAuthProvider),
      firestore:    ref.read(firebaseFirestoreProvider),
      notif:        ref.read(notificationServiceProvider), // ← inject
    );

@Riverpod(keepAlive: true)
CourseRepository courseRepository(Ref ref) => CourseRepositoryImpl(
      ref.read(firebaseFirestoreProvider),
      ref.read(notificationServiceProvider),  // ← inject
    );

@Riverpod(keepAlive: true)
PaymentRepository paymentRepository(Ref ref) => PaymentRepositoryImpl(
      ref.read(firebaseFirestoreProvider),
      ref.read(notificationServiceProvider),  // ← inject
    );
