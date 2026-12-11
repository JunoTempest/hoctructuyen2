import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../core/constants/app_enums.dart';
import '../../features/auth/domain/entities/user_entity.dart';
import '../../features/auth/presentation/providers/auth_provider.dart';
import '../../features/auth/presentation/views/forgot_pass_screen.dart';
import '../../features/auth/presentation/views/login_screen.dart';
import '../../features/auth/presentation/views/register_screen.dart';
import '../../features/auth/presentation/views/splash_screen.dart';
import '../../features/auth/presentation/views/teacher_pending_screen.dart';
import '../../features/ai_tutor/presentation/views/ai_tutor_screen.dart';
import '../../features/chat/presentation/views/chat_screen.dart';
import '../../features/classroom/presentation/views/classroom_screen.dart';
import '../../features/courses/presentation/views/course_detail_screen.dart';
import '../../features/courses/presentation/views/course_list_screen.dart';
import '../../features/courses/presentation/views/course_sessions_screen.dart';
import '../../features/courses/presentation/views/my_enrollments_screen.dart';
import '../../features/courses/presentation/views/teacher_courses_screen.dart';
import '../../features/dashboard/presentation/views/dashboard_screen.dart';
import '../../features/history/presentation/views/history_screen.dart';
import '../../features/profile/presentation/views/edit_profile_screen.dart';
import '../../features/profile/presentation/views/profile_screen.dart';
import '../../features/sessions/presentation/views/session_detail_screen.dart';
import '../../features/settings/presentation/views/settings_screen.dart';
import '../../features/payment/presentation/views/payment_screen.dart';
import '../../features/payment/presentation/views/student_payment_history_screen.dart';
import '../../features/payment/presentation/views/teacher_payout_screen.dart';
import '../../features/payment/presentation/views/admin_payout_screen.dart';
import '../../features/payment/presentation/views/admin_course_approval_screen.dart';
import '../shell/main_shell.dart';

part 'app_router.g.dart';

abstract class AppRoutes {
  static const splash          = '/';
  static const login           = '/login';
  static const register        = '/register';
  static const forgotPassword  = '/forgot-password';
  static const teacherPending  = '/teacher-pending';
  static const dashboard       = '/dashboard';
  static const courses         = '/courses';
  static const courseDetail    = '/courses/:courseId';
  static const courseSessions  = '/course-sessions/:courseId';
  static const myEnrollments   = '/my-enrollments';
  static const teacherCourses  = '/teacher-courses';
  static const history         = '/history';
  static const profile         = '/profile';
  static const editProfile     = '/profile/edit';
  static const settings        = '/settings';
  static const admin           = '/admin';
  static const classroom       = '/classroom/:sessionId';
  static const chat            = '/chat/:chatId';
  static const aiTutor         = '/ai-tutor';
  static const sessionDetail   = '/session/:sessionId';

  static String courseDetailPath(String id)    => '/courses/$id';
  static String courseSessionsPath(String id)  => '/course-sessions/$id';
  static String classroomPath(String id)       => '/classroom/$id';
  static String chatPath(String id)            => '/chat/$id';
  static String sessionDetailPath(String id)   => '/session/$id';
  static const paymentHistory      = '/payment-history';
  static const teacherPayout       = '/teacher-payout';
  static const adminPayout         = '/admin/payout';
  static const adminCourseApproval = '/admin/courses';
  static String paymentPath(String courseId) => '/payment/$courseId';
}

class _RouterNotifier extends ChangeNotifier {
  _RouterNotifier(this._ref) {
    _ref.listen<AsyncValue<UserEntity?>>(
      authStateStreamProvider,
      (_, __) => notifyListeners(),
    );
  }
  final Ref _ref;

  String? redirect(BuildContext context, GoRouterState state) {
    final authAsync = _ref.read(authStateStreamProvider);
    if (authAsync.isLoading || !authAsync.hasValue) return AppRoutes.splash;

    final user        = authAsync.value;
    final isLoggedIn  = user != null;
    final loc         = state.matchedLocation;
    final isAuthRoute = loc == AppRoutes.login     ||
                        loc == AppRoutes.register  ||
                        loc == AppRoutes.forgotPassword;

    if (!isLoggedIn && !isAuthRoute) return AppRoutes.login;
    if (isLoggedIn && isAuthRoute)   return _homeFor(user);
    if (isLoggedIn && loc == AppRoutes.splash) return _homeFor(user);

    if (isLoggedIn && user.isAdmin) return AppRoutes.login;

    if (isLoggedIn && user.isTeacherPending) {
      if (loc != AppRoutes.teacherPending) return AppRoutes.teacherPending;
      return null;
    }

    if (loc == AppRoutes.admin && user?.role != UserRole.admin) {
      return AppRoutes.dashboard;
    }

    return null;
  }

  String _homeFor(UserEntity user) {
    if (user.isTeacherPending) return AppRoutes.teacherPending;
    return AppRoutes.dashboard;
  }
}

@Riverpod(keepAlive: true)
GoRouter appRouter(Ref ref) {
  final notifier = _RouterNotifier(ref);

  return GoRouter(
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: false,
    refreshListenable: notifier,
    redirect: notifier.redirect,
    routes: [
      // ── Auth routes (no shell) ──────────────────────────
      GoRoute(path: AppRoutes.splash,
          builder: (_, __) => const SplashScreen()),
      GoRoute(path: AppRoutes.login,
          builder: (_, __) => const LoginScreen()),
      GoRoute(path: AppRoutes.register,
          builder: (_, __) => const RegisterScreen()),
      GoRoute(path: AppRoutes.forgotPassword,
          builder: (_, __) => const ForgotPasswordScreen()),
      GoRoute(path: AppRoutes.teacherPending,
          builder: (_, __) => const TeacherPendingScreen()),
      GoRoute(path: AppRoutes.editProfile,
          builder: (_, __) => const EditProfileScreen()),

      // ── Fullscreen routes (no shell) ────────────────────
      GoRoute(
        path: '/payment/:courseId',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return PaymentScreen(course: extra['course']);
        },
      ),

      GoRoute(path: AppRoutes.classroom,
        builder: (_, state) {
          final sessionId = state.pathParameters['sessionId']!;
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return ClassroomScreen(
            sessionId:    sessionId,
            channelName:  extra['channelName'] as String? ?? sessionId,
            sessionTitle: extra['title']       as String? ?? 'Buổi học',
            startTime:    extra['startTime']   as DateTime?,
            isTeacher:    extra['isTeacher']   as bool?   ?? false,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.chat,
        builder: (_, state) {
          final chatId = state.pathParameters['chatId']!;
          final extra  = state.extra as Map<String, dynamic>? ?? {};
          return ChatScreen(
            chatId:    chatId,
            otherName: extra['otherName'] as String? ?? 'Người dùng',
          );
        },
      ),

      // ── Shell routes (with bottom nav) ──────────────────
      ShellRoute(
        builder: (_, __, child) => MainShell(child: child),
        routes: [
          GoRoute(path: AppRoutes.dashboard,
              builder: (_, __) => const DashboardScreen()),
          GoRoute(path: AppRoutes.courses,
              builder: (_, __) => const CourseListScreen()),
          GoRoute(path: AppRoutes.courseDetail,
              builder: (_, s) => CourseDetailScreen(
                  courseId: s.pathParameters['courseId']!)),
          GoRoute(
            path: AppRoutes.courseSessions,
            builder: (_, s) {
              final courseId = s.pathParameters['courseId']!;
              final extra    = s.extra as Map<String, dynamic>? ?? {};
              return CourseSessionsScreen(
                courseId:    courseId,
                courseTitle: extra['title'] as String? ?? 'Khoá học',
              );
            },
          ),
          GoRoute(path: AppRoutes.myEnrollments,
              builder: (_, __) => const MyEnrollmentsScreen()),
          GoRoute(path: AppRoutes.teacherCourses,
              builder: (_, __) => const TeacherCoursesScreen()),
          GoRoute(path: AppRoutes.history,
              builder: (_, __) => const HistoryScreen()),
          GoRoute(path: AppRoutes.profile,
              builder: (_, __) => const ProfileScreen()),
          GoRoute(path: AppRoutes.settings,
              builder: (_, __) => const SettingsScreen()),
          GoRoute(path: AppRoutes.paymentHistory,
              builder: (_, s) => StudentPaymentHistoryScreen(
                  studentId: s.extra as String? ?? '')),
          GoRoute(path: AppRoutes.teacherPayout,
              builder: (_, s) => TeacherPayoutScreen(
                  teacherId: s.extra as String? ?? '')),
          GoRoute(path: AppRoutes.adminPayout,
              builder: (_, __) => const AdminPayoutScreen()),
          GoRoute(path: AppRoutes.adminCourseApproval,
              builder: (_, __) => const AdminCourseApprovalScreen()),
          GoRoute(
            path: AppRoutes.aiTutor,
          builder: (_, __) => const AiTutorScreen(),
        ),
        GoRoute(
          path: AppRoutes.sessionDetail,
            builder: (_, s) => SessionDetailScreen(
              sessionId: s.pathParameters['sessionId']!,
            ),
          ),
        ],
      ),
    ],
    errorBuilder: (_, state) => Scaffold(
      body: Center(child: Text('Lỗi điều hướng: ${state.error}')),
    ),
  );
}