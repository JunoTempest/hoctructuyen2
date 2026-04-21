// lib/features/courses/presentation/views/teacher_courses_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_enums.dart';
import '../../domain/entities/course_entity.dart';
import '../../domain/entities/course_schedule_entity.dart';
import '../../domain/entities/enrollment_entity.dart';
import '../providers/course_provider.dart';

class TeacherCoursesScreen extends ConsumerStatefulWidget {
  const TeacherCoursesScreen({super.key});
  @override
  ConsumerState<TeacherCoursesScreen> createState() => _State();
}

class _State extends ConsumerState<TeacherCoursesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }
  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    ref.listen<CourseActionState>(teacherCourseViewModelProvider, (_, next) {
      switch (next) {
        case CourseCreateSuccess(:final c):
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('✅ Đã tạo khóa "${c.title}" — chờ Admin duyệt'),
            backgroundColor: AppColors.success, behavior: SnackBarBehavior.floating));
          ref.read(teacherCourseViewModelProvider.notifier).reset();
        case CourseActionError(:final message):
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(message), backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating));
          ref.read(teacherCourseViewModelProvider.notifier).reset();
        default: break;
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Khóa học của tôi'),
        bottom: TabBar(controller: _tabs, tabs: const [
          Tab(text: 'Đang dạy'),
          Tab(text: 'Chờ duyệt'),
          Tab(text: 'Đăng ký chờ'),
        ]),
      ),
      body: TabBarView(controller: _tabs, children: [
        _ActiveCoursesTab(onCreateTap: () => _showCreate(context)),
        _PendingCoursesTab(onCreateTap: () => _showCreate(context)),
        const _EnrollmentsTab(),
      ]),
      // FAB tạo khoá học
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showCreate(context),
        tooltip: 'Tạo khóa học mới',
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showCreate(BuildContext ctx) => showModalBottomSheet(
    context: ctx, isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => const _CreateCourseSheet(),
  );
}

// ── Tab 1: Đang dạy ──────────────────────────────────────────
class _ActiveCoursesTab extends ConsumerWidget {
  const _ActiveCoursesTab({required this.onCreateTap});
  final VoidCallback onCreateTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(teacherCoursesProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Lỗi: $e')),
      data: (courses) {
        final active = courses.where((c) =>
            c.status == CourseStatus.open ||
            c.status == CourseStatus.full).toList();
        if (active.isEmpty) return _Empty(
          icon: Icons.menu_book_outlined,
          message: 'Chưa có khóa học nào đang hoạt động',
          onAction: onCreateTap,
          actionLabel: 'Tạo khóa học',
        );
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
          itemCount: active.length,
          itemBuilder: (_, i) => _CourseCard(
            course: active[i],
            onTap: () => context.push(
              AppRoutes.courseSessionsPath(active[i].courseId),
              extra: {'title': active[i].title, 'isTeacher': true},
            ),
          ),
        );
      },
    );
  }
}

// ── Tab 2: Chờ duyệt ─────────────────────────────────────────
class _PendingCoursesTab extends ConsumerWidget {
  const _PendingCoursesTab({required this.onCreateTap});
  final VoidCallback onCreateTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(teacherCoursesProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Lỗi: $e')),
      data: (courses) {
        final pending = courses.where((c) =>
            c.status == CourseStatus.pending ||
            c.status == CourseStatus.draft ||
            c.status == CourseStatus.rejected).toList();
        if (pending.isEmpty) return _Empty(
          icon: Icons.hourglass_empty_outlined,
          message: 'Không có khóa học nào đang chờ duyệt',
          onAction: onCreateTap,
          actionLabel: 'Tạo khóa học mới',
        );
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
          itemCount: pending.length,
          itemBuilder: (_, i) => _CourseCard(
            course: pending[i],
            onTap: () => context.push(AppRoutes.courseDetailPath(pending[i].courseId)),
            showActions: true,
          ),
        );
      },
    );
  }
}

// ── Tab 3: Đăng ký chờ ───────────────────────────────────────
class _EnrollmentsTab extends ConsumerWidget {
  const _EnrollmentsTab();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(teacherCoursesProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Lỗi: $e')),
      data: (courses) {
        if (courses.isEmpty) return const _Empty(
          icon: Icons.people_outline,
          message: 'Chưa có học sinh đăng ký',
        );
        return ListView(
          padding: const EdgeInsets.all(16),
          children: courses.map((course) {
            final enrollAsync = ref.watch(courseEnrollmentsProvider(course.courseId));
            return enrollAsync.when(
              loading: () => const SizedBox.shrink(),
              error:   (_, __) => const SizedBox.shrink(),
              data:    (list) {
                final pending = list.where((e) => e.isPending).toList();
                if (pending.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _CourseHeader(course: course, pendingCount: pending.length),
                    const SizedBox(height: 8),
                    ...pending.map((e) => _EnrollCard(enrollment: e, courseId: course.courseId)),
                    const SizedBox(height: 16),
                  ],
                );
              },
            );
          }).toList(),
        );
      },
    );
  }
}

// ── Course card ───────────────────────────────────────────────
class _CourseCard extends ConsumerWidget {
  const _CourseCard({
    required this.course,
    required this.onTap,
    this.showActions = false,
  });
  final CourseEntity course;
  final VoidCallback onTap;
  final bool showActions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = _statusColor(course.status);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(width: 4, height: 56,
                    decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
                const SizedBox(width: 12),
                Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(course.title, style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 3),
                    Text(course.scheduleLabel, style: const TextStyle(
                        fontSize: 12, color: AppColors.textSub)),
                  ],
                )),
                _StatusBadge(course.status),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                _Stat(Icons.people_outline,
                    '${course.enrolledCount}/${course.maxStudents} HS', AppColors.primary),
                const SizedBox(width: 14),
                _Stat(Icons.access_time_outlined,
                    '${course.totalSessions} buổi', AppColors.secondary),
                const SizedBox(width: 14),
                _Stat(Icons.payments_outlined,
                    course.formattedPrice, AppColors.success),
              ]),
              // Chờ duyệt: nút sửa/xoá
              if (showActions &&
                  (course.status == CourseStatus.pending ||
                   course.status == CourseStatus.draft  ||
                   course.status == CourseStatus.rejected)) ...[
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: () => _editCourse(context, ref, course),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Sửa'),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        foregroundColor: AppColors.primary),
                  )),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton.icon(
                    onPressed: () => _deleteCourse(context, ref, course),
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Xoá'),
                    style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 36),
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error)),
                  )),
                ]),
                if (course.status == CourseStatus.rejected)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Row(children: [
                        Icon(Icons.info_outline, size: 14, color: AppColors.error),
                        SizedBox(width: 6),
                        Expanded(child: Text(
                          'Khóa học bị từ chối. Bạn có thể sửa và gửi lại.',
                          style: TextStyle(fontSize: 11, color: AppColors.error),
                        )),
                      ]),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _editCourse(BuildContext ctx, WidgetRef ref, CourseEntity course) {
    showModalBottomSheet(
      context: ctx, isScrollControlled: true, useSafeArea: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _CreateCourseSheet(existing: course),
    );
  }

  void _deleteCourse(BuildContext ctx, WidgetRef ref, CourseEntity course) {
    showDialog(
      context: ctx,
      builder: (c) => AlertDialog(
        title: const Text('Xoá khóa học'),
        content: Text('Xoá "${course.title}"? Không thể hoàn tác.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Huỷ')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () {
              Navigator.pop(c);
              ref.read(teacherCourseViewModelProvider.notifier)
                  .deleteCourse(course.courseId);
            },
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
  }

  Color _statusColor(CourseStatus s) => switch (s) {
    CourseStatus.open     => AppColors.success,
    CourseStatus.full     => AppColors.info,
    CourseStatus.closed   => AppColors.textSub,
    CourseStatus.draft    => AppColors.warning,
    CourseStatus.pending  => const Color(0xFFf59e0b),
    CourseStatus.rejected => AppColors.error,
  };
}

// ── Enroll card ───────────────────────────────────────────────
class _EnrollCard extends ConsumerWidget {
  const _EnrollCard({required this.enrollment, required this.courseId});
  final EnrollmentEntity enrollment;
  final String courseId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final df = DateFormat('dd/MM HH:mm');
    final loading = ref.watch(teacherCourseViewModelProvider.select((s) => s is CourseLoading));
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(children: [
        CircleAvatar(radius: 18, backgroundColor: AppColors.primary.withValues(alpha: 0.1),
            child: const Icon(Icons.person_outline, size: 18, color: AppColors.primary)),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(enrollment.studentName ?? 'Học sinh',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          Text('Đăng ký: ${df.format(enrollment.createdAt)}',
              style: const TextStyle(fontSize: 11, color: AppColors.textSub)),
        ])),
        const SizedBox(width: 8),
        Row(children: [
          _ActionBtn(label: 'Xác nhận', color: AppColors.success,
            loading: loading,
            onTap: () => ref.read(teacherCourseViewModelProvider.notifier)
                .confirmEnrollment(enrollment.enrollmentId, courseId),
          ),
          const SizedBox(width: 6),
          _ActionBtn(label: 'Từ chối', color: AppColors.error,
            loading: loading,
            onTap: () => ref.read(teacherCourseViewModelProvider.notifier)
                .cancelEnrollment(enrollment.enrollmentId, courseId),
          ),
        ]),
      ]),
    );
  }
}

// ── Create / Edit course sheet ────────────────────────────────
class _CreateCourseSheet extends ConsumerStatefulWidget {
  const _CreateCourseSheet({this.existing});
  final CourseEntity? existing;
  @override
  ConsumerState<_CreateCourseSheet> createState() => _CreateCourseSheetState();
}

class _CreateCourseSheetState extends ConsumerState<_CreateCourseSheet> {
  final _formKey    = GlobalKey<FormState>();
  final _titleCtrl  = TextEditingController();
  final _descCtrl   = TextEditingController();
  final _priceCtrl  = TextEditingController();
  final _classCtrl  = TextEditingController(); // lớp học sinh (VD: Lớp 10)

  String _subject        = 'Toán';
  String _level          = 'Cơ bản';
  int    _totalSessions  = 8;
  int    _maxStudents    = 1;     // min 1 (gia sư) max 12 (đứng lớp)
  int    _durationMin    = 60;    // thời lượng mỗi buổi (phút)
  DateTime _startDate    = DateTime.now().add(const Duration(days: 7));
  final List<Map<String, int>> _schedule = [];

  static const _subjects = [
    'Toán','Lý','Hóa','Văn','Anh','Sinh','Sử','Địa',
    'Tin học','GDCD','Âm nhạc','Mỹ thuật','Thể dục','Khác',
  ];
  static const _levels = ['Cơ bản','Trung bình','Nâng cao','Luyện thi'];
  static const _days   = ['T2','T3','T4','T5','T6','T7','CN'];
  static const _durations = [30,45,60,90,120];

  // Phí: nền tảng lấy 40% (gồm 10% thuế GV)
  static const _platformRate = 0.40;
  double get _rawPrice =>
      double.tryParse(_priceCtrl.text.replaceAll('.', '').replaceAll(',', '')) ?? 0;
  double get _teacherReceives => _rawPrice * (1 - _platformRate);

  String _formatMoney(double v) {
    if (v <= 0) return '0đ';
    return '${NumberFormat('#,###').format(v.toInt())}đ';
  }

  @override
  void initState() {
    super.initState();
    // Pre-fill nếu đang sửa
    if (widget.existing != null) {
      final c = widget.existing!;
      _titleCtrl.text = c.title;
      _descCtrl.text  = c.description;
      _priceCtrl.text = c.pricePerCourse.toInt().toString();
      _subject        = c.subject;
      _level          = c.level ?? 'Cơ bản';
      _totalSessions  = c.totalSessions;
      _maxStudents    = c.maxStudents;
      _startDate      = c.startDate;
      _schedule.addAll(c.scheduleEntries.map((e) => {
        'dayOfWeek':       e.dayOfWeek,
        'hour':            e.hour,
        'minute':          e.minute,
        'durationMinutes': e.durationMinutes,
      }));
      _durationMin = c.scheduleEntries.isNotEmpty
          ? c.scheduleEntries.first.durationMinutes : 60;
    }
    // Format lại price khi gõ
    _priceCtrl.addListener(_onPriceChanged);
  }

  void _onPriceChanged() => setState(() {});

  @override
  void dispose() {
    _titleCtrl.dispose(); _descCtrl.dispose();
    _priceCtrl.dispose(); _classCtrl.dispose();
    super.dispose();
  }

  Future<void> _addDay(int i) async {
    final dow = i + 1;
    if (_schedule.any((s) => s['dayOfWeek'] == dow)) {
      setState(() => _schedule.removeWhere((s) => s['dayOfWeek'] == dow));
      return;
    }
    final t = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 14, minute: 0),
      helpText: 'Chọn giờ bắt đầu',
    );
    if (t == null || !mounted) return;
    setState(() => _schedule.add({
      'dayOfWeek':       dow,
      'hour':            t.hour,
      'minute':          t.minute,
      'durationMinutes': _durationMin,
    }));
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_schedule.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Chọn ít nhất 1 ngày học'),
          backgroundColor: AppColors.error));
      return;
    }
    final entries = _schedule.map((s) => CourseScheduleEntry(
      dayOfWeek:       s['dayOfWeek']!,
      hour:            s['hour']!,
      minute:          s['minute']!,
      durationMinutes: s['durationMinutes']!,
    )).toList();

    if (widget.existing != null) {
      await ref.read(teacherCourseViewModelProvider.notifier).updateCourse(
        courseId:       widget.existing!.courseId,
        title:          _titleCtrl.text.trim(),
        description:    _descCtrl.text.trim(),
        subject:        _subject,
        totalSessions:  _totalSessions,
        pricePerCourse: _rawPrice,
        scheduleEntries: entries,
        startDate:      _startDate,
        maxStudents:    _maxStudents,
        level:          _level,
      );
    } else {
      await ref.read(teacherCourseViewModelProvider.notifier).createCourse(
        title:          _titleCtrl.text.trim(),
        description:    _descCtrl.text.trim(),
        subject:        _subject,
        totalSessions:  _totalSessions,
        pricePerCourse: _rawPrice,
        scheduleEntries: entries,
        startDate:      _startDate,
        maxStudents:    _maxStudents,
        level:          _level,
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(teacherCourseViewModelProvider
        .select((s) => s is CourseLoading));
    final df = DateFormat('dd/MM/yyyy');
    final isEditing = widget.existing != null;

    return DraggableScrollableSheet(
      initialChildSize: 0.92, maxChildSize: 0.98,
      minChildSize: 0.5, expand: false,
      builder: (_, ctrl) => Column(children: [
        // Handle
        Container(margin: const EdgeInsets.only(top: 10, bottom: 4),
            width: 40, height: 4,
            decoration: BoxDecoration(color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2))),
        // Header
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(children: [
            Expanded(child: Text(
              isEditing ? 'Chỉnh sửa khóa học' : 'Tạo khóa học mới',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            )),
            IconButton(icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context)),
          ]),
        ),
        const Divider(height: 1),
        // Form
        Expanded(child: Form(
          key: _formKey,
          child: ListView(controller: ctrl, padding: const EdgeInsets.all(20),
            children: [
              // Tên khóa học
              _Label('Tên khóa học *'),
              TextFormField(
                controller: _titleCtrl,
                decoration: const InputDecoration(hintText: 'VD: Toán 10 – Ôn thi THPT'),
                validator: (v) => v!.trim().isEmpty ? 'Nhập tên khóa học' : null,
              ),
              const SizedBox(height: 16),

              // Mô tả
              _Label('Nội dung / Mô tả'),
              TextFormField(
                controller: _descCtrl, maxLines: 3,
                decoration: const InputDecoration(
                    hintText: 'Mô tả nội dung chương trình, mục tiêu...'),
              ),
              const SizedBox(height: 16),

              // Môn + Cấp độ
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Label('Môn học'),
                  DropdownButtonFormField<String>(
                    value: _subject,
                    decoration: const InputDecoration(),
                    items: _subjects.map((s) =>
                        DropdownMenuItem(value: s, child: Text(s))).toList(),
                    onChanged: (v) => setState(() => _subject = v!),
                  ),
                ])),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Label('Cấp độ'),
                  DropdownButtonFormField<String>(
                    value: _level,
                    decoration: const InputDecoration(),
                    items: _levels.map((l) =>
                        DropdownMenuItem(value: l, child: Text(l))).toList(),
                    onChanged: (v) => setState(() => _level = v!),
                  ),
                ])),
              ]),
              const SizedBox(height: 16),

              // Số buổi + thời lượng
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Label('Số buổi học'),
                  _Stepper(value: _totalSessions, min: 1, max: 60,
                      onChanged: (v) => setState(() => _totalSessions = v)),
                ])),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _Label('Thời lượng/buổi'),
                  DropdownButtonFormField<int>(
                    value: _durationMin,
                    decoration: const InputDecoration(),
                    items: _durations.map((d) => DropdownMenuItem(
                        value: d,
                        child: Text('$d phút'))).toList(),
                    onChanged: (v) {
                      setState(() {
                        _durationMin = v!;
                        for (final s in _schedule) {
                          s['durationMinutes'] = _durationMin;
                        }
                      });
                    },
                  ),
                ])),
              ]),
              const SizedBox(height: 16),

              // Số học sinh (1–12)
              _Label('Số học sinh tối đa'),
              Row(children: [
                Expanded(child: _Stepper(
                  value: _maxStudents, min: 1, max: 12,
                  onChanged: (v) => setState(() => _maxStudents = v),
                )),
                const SizedBox(width: 12),
                Expanded(child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: Text(
                    _maxStudents == 1 ? '👤 Gia sư 1-1' : '👥 Học nhóm ($_maxStudents HS)',
                    style: const TextStyle(fontSize: 12, color: AppColors.primary),
                    textAlign: TextAlign.center,
                  ),
                )),
              ]),
              const SizedBox(height: 16),

              // Học phí
              _Label('Học phí toàn khóa (VNĐ) *'),
              TextFormField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  hintText: '1000000',
                  suffixText: 'đ',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                validator: (v) => (v?.trim().isEmpty ?? true) ? 'Nhập học phí' : null,
              ),
              // Preview học phí thực nhận
              if (_rawPrice > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.success.withValues(alpha: 0.2)),
                  ),
                  child: Column(children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      const Text('Học phí học viên đóng:',
                          style: TextStyle(fontSize: 12, color: AppColors.textSub)),
                      Text(_formatMoney(_rawPrice),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    ]),
                    const SizedBox(height: 4),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      const Text('Nền tảng giữ lại (40%):',
                          style: TextStyle(fontSize: 12, color: AppColors.textSub)),
                      Text(_formatMoney(_rawPrice * _platformRate),
                          style: const TextStyle(fontSize: 12, color: AppColors.error)),
                    ]),
                    const Divider(height: 12),
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      const Text('✅ Giáo viên thực nhận:',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      Text(_formatMoney(_teacherReceives),
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                              color: AppColors.success)),
                    ]),
                    const SizedBox(height: 4),
                    const Text(
                      '* Bao gồm 10% thuế thu nhập cá nhân',
                      style: TextStyle(fontSize: 10, color: AppColors.textSub),
                    ),
                  ]),
                ),
              ],
              const SizedBox(height: 16),

              // Ngày bắt đầu
              _Label('Ngày bắt đầu'),
              GestureDetector(
                onTap: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: _startDate,
                    firstDate:   DateTime.now(),
                    lastDate:    DateTime.now().add(const Duration(days: 365)),
                  );
                  if (d != null) setState(() => _startDate = d);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(children: [
                    const Icon(Icons.calendar_today_outlined,
                        size: 18, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Text(df.format(_startDate),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const Spacer(),
                    const Icon(Icons.chevron_right, color: AppColors.textSub),
                  ]),
                ),
              ),
              const SizedBox(height: 16),

              // Lịch học
              _Label('Lịch học hàng tuần (chọn ngày + giờ)'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8, runSpacing: 8,
                children: List.generate(7, (i) {
                  final dow = i + 1;
                  final sel = _schedule.any((s) => s['dayOfWeek'] == dow);
                  return GestureDetector(
                    onTap: () => _addDay(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        color: sel ? AppColors.primary : Theme.of(context).colorScheme.surfaceVariant,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: sel ? AppColors.primary : AppColors.border),
                      ),
                      child: Center(child: Text(_days[i],
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
                              color: sel ? Colors.white : AppColors.textSub))),
                    ),
                  );
                }),
              ),
              if (_schedule.isNotEmpty) ...[
                const SizedBox(height: 12),
                ..._schedule.map((s) {
                  final dow = s['dayOfWeek']!;
                  final h   = s['hour']!.toString().padLeft(2, '0');
                  final m   = s['minute']!.toString().padLeft(2, '0');
                  final dur = s['durationMinutes']!;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.2)),
                    ),
                    child: Row(children: [
                      Text(_days[dow - 1], style: const TextStyle(
                          fontWeight: FontWeight.w700, color: AppColors.primary)),
                      const SizedBox(width: 12),
                      Text('$h:$m  •  $dur phút',
                          style: const TextStyle(fontSize: 13)),
                      const Spacer(),
                      GestureDetector(
                        onTap: () => setState(() =>
                            _schedule.removeWhere((x) => x['dayOfWeek'] == dow)),
                        child: const Icon(Icons.close, size: 16, color: AppColors.textSub),
                      ),
                    ]),
                  );
                }),
              ],
              const SizedBox(height: 24),

              // Submit
              SizedBox(
                width: double.infinity, height: 52,
                child: ElevatedButton(
                  onPressed: loading ? null : _submit,
                  child: loading
                      ? const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2,
                              color: Colors.white))
                      : Text(isEditing
                          ? 'Lưu thay đổi'
                          : 'Gửi đăng ký khóa học',
                          style: const TextStyle(fontSize: 15,
                              fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 8),
              if (!isEditing)
                const Center(child: Text(
                  'Khóa học sẽ được Admin xét duyệt trước khi hiển thị.',
                  style: TextStyle(fontSize: 11, color: AppColors.textSub),
                  textAlign: TextAlign.center,
                )),
              const SizedBox(height: 16),
            ],
          ),
        )),
      ]),
    );
  }
}

// ── Helpers ───────────────────────────────────────────────────
class _CourseHeader extends StatelessWidget {
  const _CourseHeader({required this.course, required this.pendingCount});
  final CourseEntity course;
  final int pendingCount;
  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 4, height: 20,
        decoration: BoxDecoration(
            color: AppColors.primary, borderRadius: BorderRadius.circular(2))),
    const SizedBox(width: 8),
    Expanded(child: Text(course.title, style: const TextStyle(
        fontWeight: FontWeight.w700, fontSize: 14))),
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20)),
      child: Text('$pendingCount chờ', style: const TextStyle(
          color: AppColors.warning, fontSize: 11, fontWeight: FontWeight.w700)),
    ),
  ]);
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.status);
  final CourseStatus status;
  @override
  Widget build(BuildContext context) {
    final color = status.color;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20)),
      child: Text(status.label, style: TextStyle(
          color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  const _ActionBtn({
    required this.label,
    required this.color,
    required this.loading,
    required this.onTap,
  });
  final String label;
  final Color color;
  final bool loading;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => ElevatedButton(
    onPressed: loading ? null : onTap,
    style: ElevatedButton.styleFrom(
        backgroundColor: color,
        minimumSize: const Size(72, 34),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        textStyle: const TextStyle(fontSize: 12)),
    child: Text(label),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.message,
      this.onAction, this.actionLabel});
  final IconData icon;
  final String message;
  final VoidCallback? onAction;
  final String? actionLabel;
  @override
  Widget build(BuildContext context) => Center(child: Padding(
    padding: const EdgeInsets.all(32),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 60, color: Colors.grey[300]),
      const SizedBox(height: 16),
      Text(message, style: const TextStyle(
          fontSize: 15, color: AppColors.textSub),
          textAlign: TextAlign.center),
      if (onAction != null && actionLabel != null) ...[
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: onAction,
          icon: const Icon(Icons.add),
          label: Text(actionLabel!),
        ),
      ],
    ]),
  ));
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(text, style: const TextStyle(
        fontSize: 13, fontWeight: FontWeight.w600)),
  );
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.min,
      required this.max, required this.onChanged});
  final int value, min, max;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Row(children: [
    _Btn(Icons.remove, value <= min ? null : () => onChanged(value - 1)),
    Expanded(child: Center(child: Text('$value',
        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)))),
    _Btn(Icons.add, value >= max ? null : () => onChanged(value + 1)),
  ]);
}

class _Btn extends StatelessWidget {
  const _Btn(this.icon, this.onTap);
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      width: 34, height: 34,
      decoration: BoxDecoration(
        color: onTap != null
            ? AppColors.primary.withValues(alpha: 0.08)
            : Theme.of(context).colorScheme.surfaceVariant,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(icon, size: 18,
          color: onTap != null ? AppColors.primary : AppColors.textSub),
    ),
  );
}

class _Stat extends StatelessWidget {
  const _Stat(this.icon, this.val, this.color);
  final IconData icon;
  final String val;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
    Icon(icon, size: 13, color: color),
    const SizedBox(width: 3),
    Text(val, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
  ]);
}
