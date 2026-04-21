// lib/features/courses/presentation/views/course_list_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_enums.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/entities/course_entity.dart';
import '../../domain/entities/enrollment_entity.dart';
import '../providers/course_provider.dart';
import '../widgets/subject_filter_bar.dart';

// ─────────────────────────────────────────────────────────────
class CourseListScreen extends ConsumerStatefulWidget {
  const CourseListScreen({super.key});
  @override
  ConsumerState<CourseListScreen> createState() => _CourseListScreenState();
}

class _CourseListScreenState extends ConsumerState<CourseListScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String? _subject, _level;
  String  _search = '';
  final   _sc     = TextEditingController();

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _sc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateStreamProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Khóa học'),
        backgroundColor: Theme.of(context).colorScheme.surface,
        bottom: TabBar(
          controller: _tabs,
          tabs: [
            const Tab(text: 'Tìm khoá học'),
            Tab(child: _EnrolledTabLabel()),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _BrowseTab(
            subject: _subject, level: _level, search: _search, sc: _sc,
            onSubject:  (s) => setState(() => _subject = s),
            onLevel:    (l) => setState(() => _level   = l),
            onSearch:   (v) => setState(() => _search  = v.toLowerCase()),
            onRequest:  () => _showRequestSheet(),
          ),
          const _EnrolledTab(),
        ],
      ),
    );
  }

  void _showRequestSheet() => showModalBottomSheet(
    context: context, isScrollControlled: true, useSafeArea: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => const _RequestSheet(),
  );
}

// ── Enrolled tab label with count ─────────────────────────────
class _EnrolledTabLabel extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(myEnrollmentsProvider).value
            ?.where((e) => e.isConfirmed || e.isPending)
            .length ?? 0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      const Text('Của tôi'),
      if (count > 0) ...[
        const SizedBox(width: 6),
        Container(
          width: 18, height: 18,
          decoration: BoxDecoration(
              color: AppColors.primary, shape: BoxShape.circle),
          child: Center(child: Text('$count',
              style: const TextStyle(color: Colors.white, fontSize: 10,
                  fontWeight: FontWeight.w800))),
        ),
      ],
    ]);
  }
}

// ─────────────────────────────────────────────────────────────
// TAB 1: Browse + Search
// ─────────────────────────────────────────────────────────────
class _BrowseTab extends ConsumerWidget {
  const _BrowseTab({
    required this.subject, required this.level, required this.search,
    required this.sc, required this.onSubject, required this.onLevel,
    required this.onSearch, required this.onRequest,
  });
  final String? subject, level;
  final String search;
  final TextEditingController sc;
  final ValueChanged<String?> onSubject, onLevel;
  final ValueChanged<String> onSearch;
  final VoidCallback onRequest;

  static const _levels = ['Cơ bản', 'Trung bình', 'Nâng cao', 'Luyện thi'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(openCoursesProvider(subject: subject));

    return Column(children: [
      // ── Search bar ────────────────────────────────────────
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: SearchBar(
          controller: sc,
          hintText: 'Tìm tên khoá học, giáo viên...',
          leading: const Icon(Icons.search, size: 20, color: AppColors.textSub),
          trailing: [
            if (sc.text.isNotEmpty)
              IconButton(icon: const Icon(Icons.clear, size: 18),
                  onPressed: () { sc.clear(); onSearch(''); }),
          ],
          padding: const WidgetStatePropertyAll(
              EdgeInsets.symmetric(horizontal: 14)),
          elevation: const WidgetStatePropertyAll(0),
          backgroundColor: WidgetStatePropertyAll(Theme.of(context).colorScheme.surface),
          side: const WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14))),
          onChanged: onSearch,
        ),
      ),

      // ── Môn học ───────────────────────────────────────────
      SubjectFilterBar(selected: subject, onChanged: onSubject),

      // ── Cấp độ chips ─────────────────────────────────────
      SizedBox(height: 36,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            _FilterChip('Tất cả cấp độ', level == null,
                () => onLevel(null)),
            ..._levels.map((l) => _FilterChip(
                l, level == l, () => onLevel(level == l ? null : l))),
          ],
        ),
      ),

      // ── Course list ───────────────────────────────────────
      Expanded(child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:   (e, _) => _ErrorState(error: '$e',
            onRetry: () => ref.invalidate(openCoursesProvider(subject: subject))),
        data: (courses) {
          // Filter client-side
          var filtered = courses.where((c) {
            if (level != null && c.level != level) return false;
            if (search.isNotEmpty) {
              final q = search.toLowerCase();
              return c.title.toLowerCase().contains(q) ||
                  (c.teacherName?.toLowerCase().contains(q) ?? false) ||
                  c.subject.toLowerCase().contains(q);
            }
            return true;
          }).toList();

          if (filtered.isEmpty) {
            return _EmptyBrowse(
              hasFilter: subject != null || level != null || search.isNotEmpty,
              onClear: () { onSubject(null); onLevel(null); onSearch(''); sc.clear(); },
              onRequest: onRequest,
            );
          }

          return RefreshIndicator(
            onRefresh: () => ref.refresh(
                openCoursesProvider(subject: subject).future),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              itemCount: filtered.length,
              itemBuilder: (_, i) => _CourseCard(
                course: filtered[i],
                onTap: () => context.push(
                    AppRoutes.courseDetailPath(filtered[i].courseId)),
              ),
            ),
          );
        },
      )),

      // ── Request button ────────────────────────────────────
      SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: OutlinedButton.icon(
            onPressed: onRequest,
            icon: const Icon(Icons.add_circle_outline, size: 16),
            label: const Text('Không tìm thấy? Yêu cầu khoá học theo nhu cầu'),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 40),
                textStyle: const TextStyle(fontSize: 12)),
          ),
        ),
      ),
    ]);
  }
}

// ─────────────────────────────────────────────────────────────
// TAB 2: Enrolled courses
// ─────────────────────────────────────────────────────────────
class _EnrolledTab extends ConsumerWidget {
  const _EnrolledTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myEnrollmentsProvider);

    ref.listen<CourseActionState>(courseViewModelProvider, (_, s) {
      if (s is CourseActionError) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(s.message), backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating));
        ref.read(courseViewModelProvider.notifier).reset();
      }
    });

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error:   (e, _) => Center(child: Text('Lỗi: $e')),
      data: (list) {
        if (list.isEmpty) return _EmptyEnrolled(
            onBrowse: () => DefaultTabController.of(context).animateTo(0));

        // Phân loại
        final active    = list.where((e) => e.isConfirmed).toList();
        final pending   = list.where((e) => e.isPending).toList();
        final completed = list.where((e) => e.isCompleted).toList();
        final cancelled = list.where((e) => e.isCancelled).toList();

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(myEnrollmentsProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              // Active banner
              if (active.isNotEmpty) ...[
                _SectionHeader(
                  icon: Icons.play_circle_outline,
                  title: 'Đang học',
                  count: active.length,
                  color: AppColors.success,
                ),
                ...active.map((e) => _EnrollCard(
                  enrollment: e,
                  onTap: () => context.push(
                    AppRoutes.courseSessionsPath(e.courseId),
                    extra: {'title': e.courseTitle ?? 'Khoá học',
                            'isTeacher': false},
                  ),
                )),
              ],

              // Pending payment
              if (pending.isNotEmpty) ...[
                _SectionHeader(
                  icon: Icons.hourglass_bottom_outlined,
                  title: 'Chờ xác nhận thanh toán',
                  count: pending.length,
                  color: AppColors.warning,
                ),
                ...pending.map((e) => _EnrollCard(
                  enrollment: e,
                  onTap: () => context.push(
                      AppRoutes.courseDetailPath(e.courseId)),
                  onCancel: () => ref.read(courseViewModelProvider.notifier)
                      .cancelEnrollment(e.enrollmentId, e.courseId),
                )),
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: AppColors.warning.withValues(alpha: 0.3))),
                  child: const Row(children: [
                    Icon(Icons.info_outline,
                        size: 14, color: AppColors.warning),
                    SizedBox(width: 8),
                    Expanded(child: Text(
                      'Đang chờ xác nhận thanh toán. '
                      'Hệ thống sẽ kích hoạt trong 24h sau khi xác minh.',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.warning),
                    )),
                  ]),
                ),
              ],

              // Completed
              if (completed.isNotEmpty) ...[
                _SectionHeader(
                  icon: Icons.check_circle_outline,
                  title: 'Đã hoàn thành',
                  count: completed.length,
                  color: AppColors.info,
                ),
                ...completed.map((e) => _EnrollCard(
                  enrollment: e,
                  onTap: () => context.push(AppRoutes.history),
                  dimmed: true,
                )),
              ],

              // Cancelled
              if (cancelled.isNotEmpty) ...[
                _SectionHeader(
                  icon: Icons.cancel_outlined,
                  title: 'Đã huỷ',
                  count: cancelled.length,
                  color: AppColors.textSub,
                ),
                ...cancelled.map((e) => _EnrollCard(
                  enrollment: e,
                  onTap: () => context.push(
                      AppRoutes.courseDetailPath(e.courseId)),
                  dimmed: true,
                )),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Course Card
// ─────────────────────────────────────────────────────────────
class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.onTap});
  final CourseEntity course;
  final VoidCallback onTap;

  static List<Color> _gradient(String s) => switch (s) {
    'Toán' => [const Color(0xFF2563EB), const Color(0xFF0EA5E9)],
    'Lý'   => [const Color(0xFF7C3AED), const Color(0xFF2563EB)],
    'Hóa'  => [const Color(0xFF059669), const Color(0xFF10B981)],
    'Văn'  => [const Color(0xFFD97706), const Color(0xFFDC2626)],
    'Anh'  => [const Color(0xFF0891B2), const Color(0xFF06B6D4)],
    'Sinh' => [const Color(0xFF16A34A), const Color(0xFF4ADE80)],
    _      => [const Color(0xFF475569), const Color(0xFF0F172A)],
  };

  @override
  Widget build(BuildContext context) {
    final fmt = NumberFormat('#,###');
    final remaining = course.remainingSlots;
    final pct = course.maxStudents > 0
        ? course.enrolledCount / course.maxStudents : 0.0;
    final slotColor = pct >= 1
        ? AppColors.error
        : pct >= 0.8 ? AppColors.warning : AppColors.success;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
          boxShadow: [BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8, offset: const Offset(0, 2))],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // ── Gradient header ─────────────────────────────
          Container(
            height: 72,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: _gradient(course.subject),
                begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(15)),
            ),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Subject + level badge
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.25),
                          borderRadius: BorderRadius.circular(20)),
                      child: Text(course.subject,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                    if (course.level != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(20)),
                        child: Text(course.level!,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 10)),
                      ),
                    ],
                  ]),
                  // Price
                  Text(course.formattedPrice,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 16,
                          fontWeight: FontWeight.w900)),
                ],
              )),
              // Per session
              Column(crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.end, children: [
                Text(course.formattedPricePerSession,
                    style: const TextStyle(
                        color: Colors.white70, fontSize: 11)),
              ]),
            ]),
          ),

          // ── Body ──────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start, children: [
              // Title
              Text(course.title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary),
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),

              // Teacher
              Row(children: [
                CircleAvatar(
                  radius: 11,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                  child: const Icon(Icons.person_outline,
                      size: 13, color: AppColors.primary),
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(
                  course.teacherName ?? 'Giáo viên',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                )),
                if (course.teacherRating != null) ...[
                  const Icon(Icons.star_rounded,
                      color: Colors.amber, size: 13),
                  Text(' ${course.teacherRating!.toStringAsFixed(1)}',
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                ],
              ]),

              const SizedBox(height: 10),
              const Divider(height: 1, color: AppColors.border),
              const SizedBox(height: 10),

              // Stats row
              Row(children: [
                _Stat(Icons.video_call_outlined,
                    '${course.totalSessions} buổi'),
                const SizedBox(width: 14),
                _Stat(Icons.calendar_today_outlined,
                    DateFormat('dd/MM/yyyy').format(course.startDate)),
                const Spacer(),
                // Slots
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: slotColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.people_outline,
                        size: 12, color: slotColor),
                    const SizedBox(width: 4),
                    Text(
                      course.isFull
                          ? 'Đã đầy'
                          : 'Còn $remaining chỗ',
                      style: TextStyle(fontSize: 11,
                          color: slotColor, fontWeight: FontWeight.w600)),
                  ]),
                ),
              ]),

              // Slot progress
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: pct.clamp(0.0, 1.0),
                  backgroundColor: Colors.grey[200],
                  valueColor: AlwaysStoppedAnimation(slotColor),
                  minHeight: 4,
                ),
              ),

              const SizedBox(height: 12),

              // CTA button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: course.isOpen ? onTap : null,
                  style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10))),
                  child: Text(
                    course.isFull
                        ? 'Đã đầy chỗ'
                        : course.isOpen
                            ? 'Xem chi tiết & Đăng ký'
                            : 'Đã đóng',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.label);
  final IconData icon; final String label;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 13, color: AppColors.textSub),
    const SizedBox(width: 4),
    Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textSub)),
  ]);
}

// ─────────────────────────────────────────────────────────────
// Enrollment Card
// ─────────────────────────────────────────────────────────────
class _EnrollCard extends StatelessWidget {
  const _EnrollCard({
    required this.enrollment, required this.onTap,
    this.onCancel, this.dimmed = false,
  });
  final EnrollmentEntity enrollment;
  final VoidCallback onTap;
  final VoidCallback? onCancel;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final e = enrollment;
    Color statusColor; String statusLabel; IconData statusIcon;

    if (e.isConfirmed) {
      statusColor = AppColors.success;
      statusLabel = 'Đang học';
      statusIcon  = Icons.play_circle_outline;
    } else if (e.isPending) {
      statusColor = AppColors.warning;
      statusLabel = 'Chờ xác nhận';
      statusIcon  = Icons.hourglass_bottom_outlined;
    } else if (e.isCompleted) {
      statusColor = AppColors.info;
      statusLabel = 'Hoàn thành';
      statusIcon  = Icons.check_circle_outline;
    } else {
      statusColor = AppColors.textSub;
      statusLabel = 'Đã huỷ';
      statusIcon  = Icons.cancel_outlined;
    }

    return Opacity(
      opacity: dimmed ? 0.6 : 1.0,
      child: Card(
        margin: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              // Icon
              Container(
                width: 46, height: 46,
                decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(statusIcon, color: statusColor, size: 22),
              ),
              const SizedBox(width: 12),

              // Info
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(e.courseTitle ?? 'Khoá học',
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 14),
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Row(children: [
                  if (e.teacherName != null) ...[
                    const Icon(Icons.person_outline,
                        size: 11, color: AppColors.textSub),
                    const SizedBox(width: 3),
                    Text(e.teacherName!,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textSub)),
                    const SizedBox(width: 8),
                  ],
                  // Progress
                  if (e.totalSessions != null) ...[
                    Icon(Icons.video_call_outlined,
                        size: 11, color: statusColor),
                    const SizedBox(width: 3),
                    Text(e.progressLabel,
                        style: TextStyle(
                            fontSize: 11, color: statusColor,
                            fontWeight: FontWeight.w600)),
                  ],
                ]),
                // Progress bar for active
                if (e.isConfirmed && e.totalSessions != null &&
                    (e.completedSessions ?? 0) > 0) ...[
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: e.progressPercent,
                      backgroundColor: Colors.grey[200],
                      valueColor:
                          AlwaysStoppedAnimation(statusColor),
                      minHeight: 4,
                    ),
                  ),
                ],
              ])),

              // Status + actions
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min, children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text(statusLabel,
                      style: TextStyle(
                          color: statusColor, fontSize: 11,
                          fontWeight: FontWeight.w600))),
                if (e.isConfirmed) ...[
                  const SizedBox(height: 6),
                  const Text('Vào học →',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.primary,
                          fontWeight: FontWeight.w600)),
                ],
                if (onCancel != null) ...[
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () => _confirmCancel(context),
                    child: const Text('Huỷ đăng ký',
                        style: TextStyle(
                            fontSize: 10, color: AppColors.error,
                            decoration: TextDecoration.underline)),
                  ),
                ],
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmCancel(BuildContext ctx) async {
    final ok = await showDialog<bool>(
      context: ctx,
      builder: (_) => AlertDialog(
        title: const Text('Huỷ đăng ký?'),
        content: Text(
            'Huỷ đăng ký khoá "${enrollment.courseTitle ?? 'này'}"?\n'
            'Nếu đã thanh toán, liên hệ admin để được hoàn tiền.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Không')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Huỷ đăng ký'),
          ),
        ],
      ),
    );
    if (ok == true) onCancel?.call();
  }
}

// ─────────────────────────────────────────────────────────────
// Section header
// ─────────────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon, required this.title,
    required this.count, required this.color,
  });
  final IconData icon; final String title;
  final int count; final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 6),
    child: Row(children: [
      Container(width: 28, height: 28,
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              shape: BoxShape.circle),
          child: Icon(icon, size: 14, color: color)),
      const SizedBox(width: 8),
      Text(title, style: TextStyle(
          fontSize: 14, fontWeight: FontWeight.w700, color: color)),
      const SizedBox(width: 6),
      Container(
        width: 20, height: 20,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Center(child: Text('$count',
            style: const TextStyle(color: Colors.white, fontSize: 10,
                fontWeight: FontWeight.w800))),
      ),
    ]),
  );
}

// ─────────────────────────────────────────────────────────────
// Empty states
// ─────────────────────────────────────────────────────────────
class _EmptyBrowse extends StatelessWidget {
  const _EmptyBrowse({
    required this.hasFilter, required this.onClear, required this.onRequest,
  });
  final bool hasFilter;
  final VoidCallback onClear, onRequest;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(hasFilter ? Icons.filter_list_off : Icons.school_outlined,
            size: 64, color: Colors.grey[300]),
        const SizedBox(height: 16),
        Text(
          hasFilter
              ? 'Không tìm thấy khoá học phù hợp'
              : 'Chưa có khoá học nào',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600,
              color: AppColors.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 6),
        Text(
          hasFilter
              ? 'Thử thay đổi bộ lọc hoặc yêu cầu khoá học mới'
              : 'Gửi yêu cầu để admin tìm giáo viên phù hợp',
          style: const TextStyle(fontSize: 13, color: AppColors.textSub),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        if (hasFilter) ...[
          OutlinedButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.clear, size: 16),
            label: const Text('Xoá bộ lọc'),
          ),
          const SizedBox(height: 10),
        ],
        ElevatedButton.icon(
          onPressed: onRequest,
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Yêu cầu khoá học theo nhu cầu'),
        ),
      ]),
    ),
  );
}

class _EmptyEnrolled extends StatelessWidget {
  const _EmptyEnrolled({required this.onBrowse});
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.menu_book_outlined, size: 64, color: Colors.grey[300]),
        const SizedBox(height: 16),
        const Text('Chưa đăng ký khoá học nào',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        const Text('Tìm và đăng ký khoá học để bắt đầu học',
            style: TextStyle(fontSize: 13, color: AppColors.textSub)),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: onBrowse,
          icon: const Icon(Icons.explore_outlined, size: 16),
          label: const Text('Tìm khoá học ngay'),
        ),
      ]),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});
  final String error; final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.wifi_off, size: 48, color: AppColors.textSub),
      const SizedBox(height: 12),
      const Text('Không thể tải dữ liệu',
          style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height: 4),
      Text(error, style: const TextStyle(
          fontSize: 12, color: AppColors.textSub)),
      const SizedBox(height: 14),
      ElevatedButton.icon(
        onPressed: onRetry,
        icon: const Icon(Icons.refresh, size: 16),
        label: const Text('Thử lại'),
      ),
    ]),
  );
}

// ─────────────────────────────────────────────────────────────
// Filter chip
// ─────────────────────────────────────────────────────────────
class _FilterChip extends StatelessWidget {
  const _FilterChip(this.label, this.selected, this.onTap);
  final String label; final bool selected; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
          color: selected ? AppColors.primary : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
              width: selected ? 1.5 : 1)),
      child: Text(label, style: TextStyle(
          fontSize: 12, fontWeight: FontWeight.w600,
          color: selected ? Colors.white : AppColors.textSecondary)),
    ),
  );
}

// ─────────────────────────────────────────────────────────────
// Request sheet
// ─────────────────────────────────────────────────────────────
class _RequestSheet extends ConsumerStatefulWidget {
  const _RequestSheet();
  @override
  ConsumerState<_RequestSheet> createState() => _RequestState();
}

class _RequestState extends ConsumerState<_RequestSheet> {
  final _subCtrl  = TextEditingController();
  final _descCtrl = TextEditingController();
  String _level = 'Cơ bản', _grade = 'Lớp 10';
  bool   _loading = false;

  static const _grades = ['Lớp 6','Lớp 7','Lớp 8','Lớp 9','Lớp 10',
      'Lớp 11','Lớp 12','Sinh viên','Khác'];
  static const _levels = ['Cơ bản','Trung bình','Nâng cao','Luyện thi'];

  @override
  void dispose() { _subCtrl.dispose(); _descCtrl.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_subCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Vui lòng nhập môn học')));
      return;
    }
    setState(() => _loading = true);
    try {
      final user = ref.read(authStateStreamProvider).value!;
      await ref.read(firebaseFirestoreProvider)
          .collection('course_requests').add({
        'studentId':   user.id,
        'studentName': user.displayName,
        'studentEmail':user.email,
        'subject':     _subCtrl.text.trim(),
        'detail':      _descCtrl.text.trim(),
        'level':       _level,
        'grade':       _grade,
        'status':      'pending',
        'createdAt':   FieldValue.serverTimestamp(),
      });
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              '✅ Đã gửi yêu cầu! Admin sẽ tìm GV phù hợp trong 1-3 ngày.'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 4),
        ));
      }
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Lỗi: $e'), backgroundColor: AppColors.error));
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        left: 20, right: 20, top: 20),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
              color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),

      const Row(children: [
        Icon(Icons.add_circle_outline, color: AppColors.primary),
        SizedBox(width: 8),
        Text('Yêu cầu khoá học theo nhu cầu',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: 4),
      const Text(
          'Admin sẽ tìm giáo viên phù hợp và liên hệ lại với bạn trong 1-3 ngày',
          style: TextStyle(fontSize: 12, color: AppColors.textSub)),
      const SizedBox(height: 16),

      TextField(controller: _subCtrl, textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
              labelText: 'Môn học cần học *',
              hintText: 'VD: Toán lớp 10, Lập trình Python...',
              prefixIcon: Icon(Icons.menu_book_outlined))),
      const SizedBox(height: 12),

      Row(children: [
        Expanded(child: DropdownButtonFormField<String>(
          value: _grade,
          decoration: const InputDecoration(labelText: 'Lớp / trình độ'),
          items: _grades.map((g) =>
              DropdownMenuItem(value: g, child: Text(g))).toList(),
          onChanged: (v) => setState(() => _grade = v!),
        )),
        const SizedBox(width: 12),
        Expanded(child: DropdownButtonFormField<String>(
          value: _level,
          decoration: const InputDecoration(labelText: 'Cấp độ'),
          items: _levels.map((l) =>
              DropdownMenuItem(value: l, child: Text(l))).toList(),
          onChanged: (v) => setState(() => _level = v!),
        )),
      ]),
      const SizedBox(height: 12),

      TextField(controller: _descCtrl, maxLines: 2,
          decoration: const InputDecoration(
              labelText: 'Ghi chú thêm (tuỳ chọn)',
              hintText: 'Mục tiêu, thời gian mong muốn, ngân sách...',
              alignLabelWithHint: true)),
      const SizedBox(height: 20),

      SizedBox(width: double.infinity, height: 50,
        child: ElevatedButton(
          onPressed: _loading ? null : _submit,
          style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12))),
          child: _loading
              ? const SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
              : const Text('Gửi yêu cầu',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        )),
    ]),
  );
}
