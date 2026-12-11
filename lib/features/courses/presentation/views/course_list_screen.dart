// lib/features/courses/presentation/views/course_list_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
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
  String? _subject;
  String _search = '';
  final _sc = TextEditingController();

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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBg : AppColors.bg,
      appBar: AppBar(
        title: const Text('Khóa học'),
        backgroundColor: surface,
        elevation: 0,
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSub,
          indicatorColor: AppColors.primary,
          indicatorWeight: 2.4,
          labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          tabs: [
            const Tab(text: 'Tìm khóa học'),
            Tab(child: _EnrolledTabLabel()),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          _BrowseTab(
            subject: _subject, search: _search, sc: _sc,
            onSubject: (s) => setState(() => _subject = s),
            onSearch: (v) => setState(() => _search = v.toLowerCase()),
            onRequest: _showRequestSheet,
          ),
          const _EnrolledTab(),
        ],
      ),
    );
  }

  void _showRequestSheet() => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => const _RequestSheet(),
  );
}

// ── Enrolled tab label with count ─────────────────────────────
class _EnrolledTabLabel extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Không còn trạng thái "chờ thanh toán": chỉ tính khóa đang học.
    final count = ref.watch(myEnrollmentsProvider).value
        ?.where((e) => e.isConfirmed)
        .length ??
        0;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      const Text('Của tôi'),
      if (count > 0) ...[
        const SizedBox(width: 6),
        Container(
          width: 18,
          height: 18,
          decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
          child: Center(
              child: Text('$count',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
        ),
      ],
    ]);
  }
}

// ─────────────────────────────────────────────────────────────
// TAB 1: Browse + Search — bộ lọc gọn: search + chip môn học
// ─────────────────────────────────────────────────────────────
class _BrowseTab extends ConsumerWidget {
  const _BrowseTab({
    required this.subject,
    required this.search,
    required this.sc,
    required this.onSubject,
    required this.onSearch,
    required this.onRequest,
  });
  final String? subject;
  final String search;
  final TextEditingController sc;
  final ValueChanged<String?> onSubject;
  final ValueChanged<String> onSearch;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final async = ref.watch(openCoursesProvider(subject: subject));

    return Column(children: [
      // ── Search bar ────────────────────────────────────────
      Container(
        color: surface,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: SizedBox(
          height: 44,
          child: TextField(
            controller: sc,
            onChanged: onSearch,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Tìm tên khóa học, giáo viên...',
              hintStyle: TextStyle(color: AppColors.textSub, fontSize: 14),
              prefixIcon: Icon(Icons.search_rounded, size: 20, color: AppColors.textSub),
              suffixIcon: sc.text.isEmpty
                  ? null
                  : IconButton(
                icon: const Icon(Icons.clear_rounded, size: 18),
                onPressed: () {
                  sc.clear();
                  onSearch('');
                },
              ),
              filled: true,
              fillColor: isDark ? AppColors.darkSurfaceVariant : AppColors.surfaceVariant,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ),

      // ── Bộ lọc môn học (đúng kiểu chip thanh đạm) ──────────
      Container(
        color: surface,
        child: SubjectFilterBar(selected: subject, onChanged: onSubject),
      ),
      Divider(height: 1, color: border),

      // ── Course list ───────────────────────────────────────
      Expanded(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => _ErrorState(
            error: '$e'.replaceAll('Exception: ', ''),
            onRetry: () => ref.invalidate(openCoursesProvider(subject: subject)),
          ),
          data: (courses) {
            final filtered = courses.where((c) {
              if (search.isEmpty) return true;
              final q = search.toLowerCase();
              return c.title.toLowerCase().contains(q) ||
                  (c.teacherName?.toLowerCase().contains(q) ?? false) ||
                  c.subject.toLowerCase().contains(q);
            }).toList();

            if (filtered.isEmpty) {
              return _EmptyBrowse(
                hasFilter: subject != null || search.isNotEmpty,
                onClear: () {
                  onSubject(null);
                  onSearch('');
                  sc.clear();
                },
                onRequest: onRequest,
              );
            }

            return RefreshIndicator(
              onRefresh: () => ref.refresh(openCoursesProvider(subject: subject).future),
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                itemCount: filtered.length,
                itemBuilder: (_, i) => _CourseCard(
                  course: filtered[i],
                  onTap: () => context.push(AppRoutes.courseDetailPath(filtered[i].courseId)),
                ),
              ),
            );
          },
        ),
      ),

      // ── Request button ────────────────────────────────────
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: OutlinedButton.icon(
            onPressed: onRequest,
            icon: const Icon(Icons.add_circle_outline, size: 16),
            label: const Text('Không tìm thấy? Yêu cầu khóa học theo nhu cầu'),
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
// TAB 2: Enrolled courses — bỏ hẳn mục "chờ thanh toán"
// ─────────────────────────────────────────────────────────────
class _EnrolledTab extends ConsumerWidget {
  const _EnrolledTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myEnrollmentsProvider);

    ref.listen<CourseActionState>(courseViewModelProvider, (_, s) {
      if (s is CourseActionError) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(s.message),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating));
        ref.read(courseViewModelProvider.notifier).reset();
      }
    });

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Lỗi: $e')),
      data: (list) {
        if (list.isEmpty) {
          return _EmptyEnrolled(onBrowse: () => DefaultTabController.of(context).animateTo(0));
        }

        // Không còn trạng thái "pending" (chờ thanh toán): mọi đăng ký
        // thành công đều confirmed ngay.
        final active = list.where((e) => e.isConfirmed).toList();
        final completed = list.where((e) => e.isCompleted).toList();
        final cancelled = list.where((e) => e.isCancelled).toList();

        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(myEnrollmentsProvider),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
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
                    extra: {'title': e.courseTitle ?? 'Khoá học', 'isTeacher': false},
                  ),
                )),
                const SizedBox(height: 8),
              ],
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
                const SizedBox(height: 8),
              ],
              if (cancelled.isNotEmpty) ...[
                _SectionHeader(
                  icon: Icons.cancel_outlined,
                  title: 'Đã huỷ',
                  count: cancelled.length,
                  color: AppColors.textSub,
                ),
                ...cancelled.map((e) => _EnrollCard(
                  enrollment: e,
                  onTap: () => context.push(AppRoutes.courseDetailPath(e.courseId)),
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
// Course Card — ảnh/cover lớn ở trên, thông tin gọn bên dưới
// ─────────────────────────────────────────────────────────────

// Mỗi môn học có 1 icon + 1 tông màu nhấn riêng — dùng làm cover khi
// khóa học chưa có thumbnailUrl thật, để card không bị trống trơn.
const Map<String, ({IconData icon, Color color})> _subjectStyle = {
  'Toán': (icon: Icons.functions_rounded, color: Color(0xFF3B82F6)),
  'Lý':   (icon: Icons.bolt_rounded, color: Color(0xFFF59E0B)),
  'Hóa':  (icon: Icons.science_outlined, color: Color(0xFF10B981)),
  'Văn':  (icon: Icons.menu_book_rounded, color: Color(0xFFEF4444)),
  'Anh':  (icon: Icons.language_rounded, color: Color(0xFF8B5CF6)),
  'Sinh': (icon: Icons.eco_outlined, color: Color(0xFF22C55E)),
  'Sử':   (icon: Icons.account_balance_outlined, color: Color(0xFFA16207)),
  'Địa':  (icon: Icons.public_rounded, color: Color(0xFF0EA5E9)),
};

({IconData icon, Color color}) _styleFor(String subject) =>
    _subjectStyle[subject] ?? (icon: Icons.school_outlined, color: AppColors.primary);

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.onTap});
  final CourseEntity course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textMain = isDark ? Colors.white : AppColors.textPrimary;
    final style = _styleFor(course.subject);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.0 : 0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Cover: ảnh thật nếu có, ngược lại nền theo môn học ──
            _CourseCover(course: course, style: style),

            // ── Body ──────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(course.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15.5, fontWeight: FontWeight.w700, height: 1.25, color: textMain)),
                  const SizedBox(height: 8),
                  Row(children: [
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: style.color.withValues(alpha: 0.12),
                      child: Icon(Icons.person_outline_rounded, size: 13, color: style.color),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(course.teacherName ?? 'Giáo viên',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: AppColors.textSub)),
                    ),
                    if (course.teacherRating != null) ...[
                      const Icon(Icons.star_rounded, size: 14, color: Color(0xFFF2A93B)),
                      const SizedBox(width: 2),
                      Text(course.teacherRating!.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ],
                  ]),
                  const SizedBox(height: 10),
                  Divider(height: 1, color: border),
                  const SizedBox(height: 10),
                  Row(children: [
                    Icon(
                      course.isFull ? Icons.group_off_outlined : Icons.group_outlined,
                      size: 14,
                      color: course.isFull ? AppColors.error : AppColors.textSub,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      course.isFull ? 'Đã đầy' : 'Còn ${course.remainingSlots} chỗ',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: course.isFull ? AppColors.error : AppColors.textSub),
                    ),
                    const Spacer(),
                    Text(
                      course.isOpen ? 'Xem chi tiết & Đăng ký' : 'Xem chi tiết',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.primary),
                    ),
                    const SizedBox(width: 2),
                    const Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.primary),
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Phần cover (ảnh) phía trên card: hiển thị thumbnailUrl thật nếu có,
/// ngược lại dùng nền màu theo môn học + icon lớn làm placeholder.
/// Badge giá / số buổi / môn học được đặt nổi trên cover để tận dụng
/// không gian, tránh lặp lại thông tin ở phần thân.
class _CourseCover extends StatelessWidget {
  const _CourseCover({required this.course, required this.style});
  final CourseEntity course;
  final ({IconData icon, Color color}) style;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Nền: ảnh thật hoặc placeholder theo môn học
          if (course.thumbnailUrl != null && course.thumbnailUrl!.isNotEmpty)
            Image.network(
              course.thumbnailUrl!,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _CoverPlaceholder(style: style),
              loadingBuilder: (context, child, progress) =>
              progress == null ? child : _CoverPlaceholder(style: style),
            )
          else
            _CoverPlaceholder(style: style),

          // Lớp gradient mờ phía dưới để chữ/badge nổi rõ trên mọi ảnh
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Color(0x33000000)],
                stops: [0.5, 1.0],
              ),
            ),
          ),

          // Badge môn học — góc trên trái
          Positioned(
            top: 10, left: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(style.icon, size: 12, color: style.color),
                const SizedBox(width: 4),
                Text(course.subject,
                    style: TextStyle(color: style.color, fontSize: 11.5, fontWeight: FontWeight.w700)),
                if (course.level != null) ...[
                  Text(' · ${course.level}',
                      style: const TextStyle(color: AppColors.textSub, fontSize: 11.5, fontWeight: FontWeight.w600)),
                ],
              ]),
            ),
          ),

          // Giá — góc trên phải
          Positioned(
            top: 10, right: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(course.formattedPrice,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
            ),
          ),

          // Lịch học + số buổi — góc dưới trái, đè trên gradient mờ
          Positioned(
            bottom: 9, left: 10, right: 10,
            child: Row(children: [
              const Icon(Icons.calendar_today_rounded, size: 12, color: Colors.white),
              const SizedBox(width: 4),
              Expanded(
                child: Text(course.scheduleLabel,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.video_call_rounded, size: 12, color: Colors.white),
              const SizedBox(width: 3),
              Text('${course.totalSessions} buổi',
                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        ],
      ),
    );
  }
}

class _CoverPlaceholder extends StatelessWidget {
  const _CoverPlaceholder({required this.style});
  final ({IconData icon, Color color}) style;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          style.color.withValues(alpha: 0.16),
          style.color.withValues(alpha: 0.06),
        ],
      ),
    ),
    child: Center(
      child: Icon(style.icon, size: 46, color: style.color.withValues(alpha: 0.55)),
    ),
  );
}

// ─────────────────────────────────────────────────────────────
// Enrollment Card — bỏ nhánh "pending"
// ─────────────────────────────────────────────────────────────
class _EnrollCard extends StatelessWidget {
  const _EnrollCard({
    required this.enrollment,
    required this.onTap,
    this.onCancel,
    this.dimmed = false,
  });
  final EnrollmentEntity enrollment;
  final VoidCallback onTap;
  final VoidCallback? onCancel;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textMain = isDark ? Colors.white : AppColors.textPrimary;
    final e = enrollment;

    Color statusColor;
    String statusLabel;
    IconData statusIcon;
    if (e.isConfirmed) {
      statusColor = AppColors.success;
      statusLabel = 'Đang học';
      statusIcon = Icons.play_circle_outline;
    } else if (e.isCompleted) {
      statusColor = AppColors.info;
      statusLabel = 'Hoàn thành';
      statusIcon = Icons.check_circle_outline;
    } else {
      statusColor = AppColors.textSub;
      statusLabel = 'Đã huỷ';
      statusIcon = Icons.cancel_outlined;
    }

    return Opacity(
      opacity: dimmed ? 0.6 : 1.0,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: border),
          ),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12)),
              child: Icon(statusIcon, color: statusColor, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.courseTitle ?? 'Khoá học',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: textMain),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Row(children: [
                    if (e.teacherName != null) ...[
                      Icon(Icons.person_outline, size: 11, color: AppColors.textSub),
                      const SizedBox(width: 3),
                      Text(e.teacherName!, style: TextStyle(fontSize: 11, color: AppColors.textSub)),
                      const SizedBox(width: 8),
                    ],
                    if (e.totalSessions != null) ...[
                      Icon(Icons.video_call_outlined, size: 11, color: statusColor),
                      const SizedBox(width: 3),
                      Text(e.progressLabel,
                          style: TextStyle(
                              fontSize: 11, color: statusColor, fontWeight: FontWeight.w600)),
                    ],
                  ]),
                  if (e.isConfirmed && e.totalSessions != null && (e.completedSessions ?? 0) > 0) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: e.progressPercent,
                        backgroundColor: Colors.grey[200],
                        valueColor: AlwaysStoppedAnimation(statusColor),
                        minHeight: 4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
                  child: Text(statusLabel,
                      style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
                if (e.isConfirmed) ...[
                  const SizedBox(height: 6),
                  const Text('Vào học →',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600)),
                ],
                if (onCancel != null) ...[
                  const SizedBox(height: 4),
                  GestureDetector(
                    onTap: () => _confirmCancel(context),
                    child: const Text('Huỷ đăng ký',
                        style: TextStyle(
                            fontSize: 10, color: AppColors.error, decoration: TextDecoration.underline)),
                  ),
                ],
              ],
            ),
          ]),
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
            'Huỷ khoá "${enrollment.courseTitle ?? 'này'}"?\n'
                'Nếu đã thanh toán, liên hệ admin để được hoàn tiền.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Không')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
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
    required this.icon,
    required this.title,
    required this.count,
    required this.color,
  });
  final IconData icon;
  final String title;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 6),
    child: Row(children: [
      Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.1), shape: BoxShape.circle),
          child: Icon(icon, size: 13, color: color)),
      const SizedBox(width: 8),
      Text(title, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: color)),
      const SizedBox(width: 6),
      Container(
        width: 19,
        height: 19,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Center(
            child: Text('$count',
                style:
                const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w800))),
      ),
    ]),
  );
}

// ─────────────────────────────────────────────────────────────
// Empty states
// ─────────────────────────────────────────────────────────────
class _EmptyBrowse extends StatelessWidget {
  const _EmptyBrowse({
    required this.hasFilter,
    required this.onClear,
    required this.onRequest,
  });
  final bool hasFilter;
  final VoidCallback onClear, onRequest;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      const SizedBox(height: 60),
      Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(hasFilter ? Icons.filter_list_off_rounded : Icons.school_outlined,
                size: 48, color: AppColors.textSub),
            const SizedBox(height: 14),
            Text(
              hasFilter ? 'Không tìm thấy khóa học phù hợp' : 'Chưa có khóa học nào đang mở',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              hasFilter
                  ? 'Thử thay đổi bộ lọc hoặc yêu cầu khóa học mới'
                  : 'Gửi yêu cầu để admin tìm giáo viên phù hợp',
              style: TextStyle(fontSize: 13, color: AppColors.textSub),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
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
              label: const Text('Yêu cầu khóa học theo nhu cầu'),
            ),
          ]),
        ),
      ),
    ],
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
        Icon(Icons.menu_book_outlined, size: 56, color: AppColors.textSub),
        const SizedBox(height: 14),
        const Text('Chưa đăng ký khóa học nào',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text('Tìm và đăng ký khóa học để bắt đầu học',
            style: TextStyle(fontSize: 13, color: AppColors.textSub)),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: onBrowse,
          icon: const Icon(Icons.explore_outlined, size: 16),
          label: const Text('Tìm khóa học ngay'),
        ),
      ]),
    ),
  );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: [
      const SizedBox(height: 60),
      Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.wifi_off_rounded, size: 48, color: AppColors.textSub),
          const SizedBox(height: 12),
          const Text('Không tải được dữ liệu', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(error,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.textSub)),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 16),
            label: const Text('Thử lại'),
          ),
        ]),
      ),
    ],
  );
}

// ─────────────────────────────────────────────────────────────
// Request sheet — giữ nguyên (không liên quan tới lỗi cần sửa)
// ─────────────────────────────────────────────────────────────
class _RequestSheet extends ConsumerStatefulWidget {
  const _RequestSheet();
  @override
  ConsumerState<_RequestSheet> createState() => _RequestState();
}

class _RequestState extends ConsumerState<_RequestSheet> {
  final _subCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String _level = 'Cơ bản', _grade = 'Lớp 10';
  bool _loading = false;

  static const _grades = [
    'Lớp 6', 'Lớp 7', 'Lớp 8', 'Lớp 9', 'Lớp 10',
    'Lớp 11', 'Lớp 12', 'Sinh viên', 'Khác',
  ];
  static const _levels = ['Cơ bản', 'Trung bình', 'Nâng cao', 'Luyện thi'];

  @override
  void dispose() {
    _subCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_subCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Vui lòng nhập môn học')));
      return;
    }
    setState(() => _loading = true);
    try {
      final user = ref.read(authStateStreamProvider).value!;
      await ref.read(firebaseFirestoreProvider).collection('course_requests').add({
        'studentId': user.id,
        'studentName': user.displayName,
        'studentEmail': user.email,
        'subject': _subCtrl.text.trim(),
        'detail': _descCtrl.text.trim(),
        'level': _level,
        'grade': _grade,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Đã gửi yêu cầu! Admin sẽ tìm GV phù hợp trong 1-3 ngày.'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 4),
        ));
      }
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Lỗi: $e'), backgroundColor: AppColors.error));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24, left: 20, right: 20, top: 20),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(
          width: 40,
          height: 4,
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
      const Row(children: [
        Icon(Icons.add_circle_outline, color: AppColors.primary),
        SizedBox(width: 8),
        Text('Yêu cầu khóa học theo nhu cầu',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
      ]),
      const SizedBox(height: 4),
      Text('Admin sẽ tìm giáo viên phù hợp và liên hệ lại với bạn trong 1-3 ngày',
          style: TextStyle(fontSize: 12, color: AppColors.textSub)),
      const SizedBox(height: 16),
      TextField(
          controller: _subCtrl,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
              labelText: 'Môn học cần học *',
              hintText: 'VD: Toán lớp 10, Lập trình Python...',
              prefixIcon: Icon(Icons.menu_book_outlined))),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(
            child: DropdownButtonFormField<String>(
              value: _grade,
              decoration: const InputDecoration(labelText: 'Lớp / trình độ'),
              items: _grades.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
              onChanged: (v) => setState(() => _grade = v!),
            )),
        const SizedBox(width: 12),
        Expanded(
            child: DropdownButtonFormField<String>(
              value: _level,
              decoration: const InputDecoration(labelText: 'Cấp độ'),
              items: _levels.map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
              onChanged: (v) => setState(() => _level = v!),
            )),
      ]),
      const SizedBox(height: 12),
      TextField(
          controller: _descCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
              labelText: 'Ghi chú thêm (tuỳ chọn)',
              hintText: 'Mục tiêu, thời gian mong muốn, ngân sách...',
              alignLabelWithHint: true)),
      const SizedBox(height: 20),
      SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: _loading ? null : _submit,
          style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          child: _loading
              ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Gửi yêu cầu', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        ),
      ),
    ]),
  );
}