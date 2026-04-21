// lib/features/auth/presentation/views/register_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_enums.dart';
import '../providers/auth_provider.dart';
import '../providers/auth_state.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});
  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }
  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authViewModelProvider, (_, next) {
      switch (next) {
        case AuthSuccess(:final user):
          if (user.isTeacher && user.isTeacherPending) {
            context.go(AppRoutes.teacherPending);
          } else {
            context.go(AppRoutes.dashboard);
          }
        case AuthFailure(:final message):
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(message),
            backgroundColor: AppColors.error,
            behavior: SnackBarBehavior.floating,
          ));
          ref.read(authViewModelProvider.notifier).reset();
        default: break;
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đăng ký tài khoản'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Học sinh'),
            Tab(text: 'Giáo viên'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _StudentRegisterForm(),
          _TeacherRegisterForm(),
        ],
      ),
    );
  }
}

// ── Student register ──────────────────────────────────────────
class _StudentRegisterForm extends ConsumerStatefulWidget {
  const _StudentRegisterForm();
  @override
  ConsumerState<_StudentRegisterForm> createState() => _StudentState();
}

class _StudentState extends ConsumerState<_StudentRegisterForm> {
  final _key      = GlobalKey<FormState>();
  final _name     = TextEditingController();
  final _email    = TextEditingController();
  final _phone    = TextEditingController();
  final _pass     = TextEditingController();
  final _passConf = TextEditingController();
  bool _obscure1  = true;
  bool _obscure2  = true;
  String _grade   = 'Lớp 10';

  static const _grades = [
    'Lớp 1','Lớp 2','Lớp 3','Lớp 4','Lớp 5',
    'Lớp 6','Lớp 7','Lớp 8','Lớp 9',
    'Lớp 10','Lớp 11','Lớp 12',
    'Sinh viên ĐH/CĐ','Khác',
  ];

  @override
  void dispose() {
    _name.dispose(); _email.dispose(); _phone.dispose();
    _pass.dispose(); _passConf.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_key.currentState!.validate()) return;
    await ref.read(authViewModelProvider.notifier).registerStudent(
      email:       _email.text.trim(),
      password:    _pass.text,
      displayName: _name.text.trim(),
      phoneNumber: _phone.text.trim(),
      currentGrade: _grade,
    );
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(authViewModelProvider) is AuthLoading;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _key,
        child: Column(children: [
          _Field(_name,  'Họ và tên', icon: Icons.person_outline,
              validator: (v) => v!.trim().isEmpty ? 'Nhập họ tên' : null),
          const SizedBox(height: 14),
          _Field(_email, 'Email', icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              validator: (v) => !v!.contains('@') ? 'Email không hợp lệ' : null),
          const SizedBox(height: 14),
          _Field(_phone, 'Số điện thoại', icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              validator: (v) => v!.trim().length < 9 ? 'SĐT không hợp lệ' : null),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _grade,
            decoration: const InputDecoration(
              labelText: 'Lớp/cấp học hiện tại',
              prefixIcon: Icon(Icons.school_outlined),
            ),
            items: _grades.map((g) =>
                DropdownMenuItem(value: g, child: Text(g))).toList(),
            onChanged: (v) => setState(() => _grade = v!),
          ),
          const SizedBox(height: 14),
          _Field(_pass, 'Mật khẩu', icon: Icons.lock_outline,
              obscure: _obscure1,
              toggleObscure: () => setState(() => _obscure1 = !_obscure1),
              validator: (v) => v!.length < 6 ? 'Tối thiểu 6 ký tự' : null),
          const SizedBox(height: 14),
          _Field(_passConf, 'Nhập lại mật khẩu', icon: Icons.lock_outline,
              obscure: _obscure2,
              toggleObscure: () => setState(() => _obscure2 = !_obscure2),
              validator: (v) => v != _pass.text ? 'Mật khẩu không khớp' : null),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: loading ? null : _submit,
              child: loading
                  ? const SizedBox(width: 22, height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2,
                          color: Colors.white))
                  : const Text('Đăng ký'),
            ),
          ),
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Text('Đã có tài khoản? ',
                style: TextStyle(color: AppColors.textSub)),
            GestureDetector(
              onTap: () => context.go(AppRoutes.login),
              child: const Text('Đăng nhập',
                  style: TextStyle(color: AppColors.primary,
                      fontWeight: FontWeight.w600)),
            ),
          ]),
        ]),
      ),
    );
  }
}

// ── Teacher register ──────────────────────────────────────────
class _TeacherRegisterForm extends ConsumerStatefulWidget {
  const _TeacherRegisterForm();
  @override
  ConsumerState<_TeacherRegisterForm> createState() => _TeacherState();
}

class _TeacherState extends ConsumerState<_TeacherRegisterForm> {
  final _key      = GlobalKey<FormState>();
  final _name     = TextEditingController();
  final _email    = TextEditingController();
  final _phone    = TextEditingController();
  final _pass     = TextEditingController();
  final _passConf = TextEditingController();
  bool _obscure1  = true;
  bool _obscure2  = true;
  int _step       = 0; // 0=thông tin cơ bản, 1=hồ sơ

  // Upload placeholders — thực tế dùng image_picker + Firebase Storage
  String? _cccdFrontPath;
  String? _cccdBackPath;
  List<String> _degreePaths = [];
  String? _studentCardPath;
  String? _transcriptPath;
  bool _isStudent = false; // còn là SV, chưa có bằng

  @override
  void dispose() {
    _name.dispose(); _email.dispose(); _phone.dispose();
    _pass.dispose(); _passConf.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    await ref.read(authViewModelProvider.notifier).registerTeacher(
      email:          _email.text.trim(),
      password:       _pass.text,
      displayName:    _name.text.trim(),
      phoneNumber:    _phone.text.trim(),
      cccdFrontUrl:   _cccdFrontPath ?? '',
      cccdBackUrl:    _cccdBackPath  ?? '',
      degreeUrls:     _degreePaths,
      studentCardUrl: _studentCardPath,
      transcriptUrl:  _transcriptPath,
    );
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(authViewModelProvider) is AuthLoading;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: _step == 0 ? _buildStep0(loading) : _buildStep1(loading),
    );
  }

  Widget _buildStep0(bool loading) => Form(
    key: _key,
    child: Column(children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Row(children: [
          Icon(Icons.info_outline, color: AppColors.primary, size: 18),
          SizedBox(width: 8),
          Expanded(child: Text(
            'Tài khoản giáo viên cần được Admin xét duyệt hồ sơ trước khi sử dụng (1-3 ngày làm việc).',
            style: TextStyle(fontSize: 12, color: AppColors.primary),
          )),
        ]),
      ),
      const SizedBox(height: 16),
      _Field(_name,  'Họ và tên đầy đủ', icon: Icons.person_outline,
          validator: (v) => v!.trim().isEmpty ? 'Nhập họ tên' : null),
      const SizedBox(height: 14),
      _Field(_email, 'Email đăng ký', icon: Icons.email_outlined,
          keyboardType: TextInputType.emailAddress,
          validator: (v) => !v!.contains('@') ? 'Email không hợp lệ' : null),
      const SizedBox(height: 14),
      _Field(_phone, 'Số điện thoại', icon: Icons.phone_outlined,
          keyboardType: TextInputType.phone,
          validator: (v) => v!.trim().length < 9 ? 'SĐT không hợp lệ' : null),
      const SizedBox(height: 14),
      _Field(_pass, 'Mật khẩu', icon: Icons.lock_outline,
          obscure: _obscure1,
          toggleObscure: () => setState(() => _obscure1 = !_obscure1),
          validator: (v) => v!.length < 6 ? 'Tối thiểu 6 ký tự' : null),
      const SizedBox(height: 14),
      _Field(_passConf, 'Nhập lại mật khẩu', icon: Icons.lock_outline,
          obscure: _obscure2,
          toggleObscure: () => setState(() => _obscure2 = !_obscure2),
          validator: (v) => v != _pass.text ? 'Mật khẩu không khớp' : null),
      const SizedBox(height: 24),
      SizedBox(
        width: double.infinity, height: 50,
        child: ElevatedButton(
          onPressed: () {
            if (_key.currentState!.validate()) setState(() => _step = 1);
          },
          child: const Text('Tiếp theo: Nộp hồ sơ →'),
        ),
      ),
      const SizedBox(height: 16),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('Đã có tài khoản? ',
            style: TextStyle(color: AppColors.textSub)),
        GestureDetector(
          onTap: () => context.go(AppRoutes.login),
          child: const Text('Đăng nhập',
              style: TextStyle(color: AppColors.primary,
                  fontWeight: FontWeight.w600)),
        ),
      ]),
    ]),
  );

  Widget _buildStep1(bool loading) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      // Back
      TextButton.icon(
        onPressed: () => setState(() => _step = 0),
        icon: const Icon(Icons.arrow_back, size: 18),
        label: const Text('Quay lại'),
      ),
      const SizedBox(height: 8),
      // CCCD
      _SectionTitle('1. Ảnh CCCD/CMND (2 mặt)'),
      Row(children: [
        Expanded(child: _UploadBox(
          label: 'Mặt trước',
          filePath: _cccdFrontPath,
          onTap: () => _pickFile('cccd_front'),
        )),
        const SizedBox(width: 12),
        Expanded(child: _UploadBox(
          label: 'Mặt sau',
          filePath: _cccdBackPath,
          onTap: () => _pickFile('cccd_back'),
        )),
      ]),
      const SizedBox(height: 20),
      // Bằng cấp
      Row(children: [
        const Expanded(child: _SectionTitle('2. Bằng cấp / Chứng chỉ')),
        Switch(
          value: _isStudent,
          onChanged: (v) => setState(() => _isStudent = v),
        ),
        Text(_isStudent ? 'Còn là SV' : 'Đã có bằng',
            style: const TextStyle(fontSize: 12)),
      ]),
      if (!_isStudent) ...[
        const Text('Tải ảnh bằng cấp/chứng chỉ:',
            style: TextStyle(fontSize: 12, color: AppColors.textSub)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 10, children: [
          ..._degreePaths.asMap().entries.map((e) =>
              _UploadBox(label: 'Bằng ${e.key+1}', filePath: e.value,
                  onTap: () => _pickFile('degree_${e.key}'))),
          _UploadBox(label: '+ Thêm', filePath: null,
              onTap: () => _pickFile('degree_new')),
        ]),
      ] else ...[
        const Text('Nộp thẻ sinh viên + bảng điểm học kỳ gần nhất:',
            style: TextStyle(fontSize: 12, color: AppColors.textSub)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: _UploadBox(label: 'Thẻ sinh viên',
              filePath: _studentCardPath,
              onTap: () => _pickFile('student_card'))),
          const SizedBox(width: 12),
          Expanded(child: _UploadBox(label: 'Bảng điểm',
              filePath: _transcriptPath,
              onTap: () => _pickFile('transcript'))),
        ]),
      ],
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.warning.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          '⚠️  Ảnh phải rõ nét, không bị che khuất. Thông tin sai sẽ bị từ chối.',
          style: TextStyle(fontSize: 11, color: AppColors.warning),
        ),
      ),
      const SizedBox(height: 24),
      SizedBox(
        width: double.infinity, height: 50,
        child: ElevatedButton(
          onPressed: loading ? null : _validateAndSubmit,
          child: loading
              ? const SizedBox(width: 22, height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2,
                      color: Colors.white))
              : const Text('Nộp hồ sơ đăng ký'),
        ),
      ),
    ],
  );

  void _validateAndSubmit() {
    final missing = <String>[];
    if (_cccdFrontPath == null) missing.add('ảnh CCCD mặt trước');
    if (_cccdBackPath  == null) missing.add('ảnh CCCD mặt sau');
    if (!_isStudent && _degreePaths.isEmpty) missing.add('bằng cấp');
    if (_isStudent && _studentCardPath == null) missing.add('thẻ sinh viên');
    if (_isStudent && _transcriptPath  == null) missing.add('bảng điểm');
    if (missing.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Vui lòng tải lên: ${missing.join(', ')}'),
        backgroundColor: AppColors.error,
      ));
      return;
    }
    _submit();
  }

  // TODO: thay bằng image_picker thực tế
  void _pickFile(String type) {
    setState(() {
      switch (type) {
        case 'cccd_front':  _cccdFrontPath  = 'cccd_front_placeholder'; break;
        case 'cccd_back':   _cccdBackPath   = 'cccd_back_placeholder';  break;
        case 'student_card': _studentCardPath = 'student_card_placeholder'; break;
        case 'transcript':  _transcriptPath  = 'transcript_placeholder'; break;
        case 'degree_new':
          _degreePaths = [..._degreePaths, 'degree_${_degreePaths.length}_placeholder'];
          break;
        default:
          if (type.startsWith('degree_')) {
            final idx = int.tryParse(type.split('_').last) ?? 0;
            final list = List<String>.from(_degreePaths);
            if (idx < list.length) list[idx] = 'degree_${idx}_placeholder';
            _degreePaths = list;
          }
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('📎 Ảnh đã chọn (demo — tích hợp image_picker sau)'),
      duration: Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
    ));
  }
}

// ── Teacher pending screen ────────────────────────────────────
class TeacherPendingScreen extends ConsumerWidget {
  const TeacherPendingScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateStreamProvider).value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trạng thái tài khoản'),
        actions: [
          TextButton(
            onPressed: () => ref.read(authViewModelProvider.notifier).logout(),
            child: const Text('Đăng xuất',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.pending_outlined,
                    size: 44, color: AppColors.warning),
              ),
              const SizedBox(height: 20),
              const Text(
                'Tài khoản chưa được kích hoạt',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Vui lòng chờ xét duyệt!\nChúng tôi làm việc trong khoảng 1-3 ngày\nkể từ khi bạn nộp hồ sơ.',
                style: TextStyle(fontSize: 15, color: AppColors.textSecondary,
                    height: 1.6),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              // Xem lại hồ sơ đã nộp
              OutlinedButton.icon(
                onPressed: () => _showSubmittedInfo(context, user),
                icon: const Icon(Icons.folder_open_outlined),
                label: const Text('Xem thông tin đã nộp'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 48),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSubmittedInfo(BuildContext ctx, dynamic user) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.6, maxChildSize: 0.9, minChildSize: 0.4,
        expand: false,
        builder: (_, sc) => ListView(
          controller: sc,
          padding: const EdgeInsets.all(24),
          children: [
            const Text('Hồ sơ đã nộp',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            if (user != null) ...[
              _InfoRow('Họ tên',  user.displayName),
              _InfoRow('Email',   user.email),
              _InfoRow('SĐT',     user.phoneNumber ?? 'Chưa cập nhật'),
              _InfoRow('CCCD mặt trước',
                  user.cccdFrontUrl != null ? '✅ Đã tải lên' : '❌ Chưa có'),
              _InfoRow('CCCD mặt sau',
                  user.cccdBackUrl != null ? '✅ Đã tải lên' : '❌ Chưa có'),
              _InfoRow('Bằng cấp / Thẻ SV',
                  (user.degreeUrls?.isNotEmpty == true ||
                      user.studentCardUrl != null)
                      ? '✅ Đã tải lên' : '❌ Chưa có'),
            ],
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                '📌 Thông tin đã nộp không thể chỉnh sửa. Nếu có sai sót, vui lòng liên hệ hỗ trợ.',
                style: TextStyle(fontSize: 12, color: AppColors.info),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _InfoRow(String label, String value) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(width: 140,
          child: Text(label, style: const TextStyle(
              fontSize: 13, color: AppColors.textSub))),
      Expanded(child: Text(value, style: const TextStyle(
          fontSize: 13, fontWeight: FontWeight.w500))),
    ],
  ),
);

// ── Shared widgets ────────────────────────────────────────────
class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(
        fontSize: 13, fontWeight: FontWeight.w600)),
  );
}

class _UploadBox extends StatelessWidget {
  const _UploadBox({
    required this.label,
    required this.filePath,
    required this.onTap,
  });
  final String label;
  final String? filePath;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 90,
      decoration: BoxDecoration(
        color: filePath != null
            ? AppColors.success.withValues(alpha: 0.08)
            : Theme.of(context).colorScheme.surface,
        border: Border.all(
            color: filePath != null ? AppColors.success : AppColors.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            filePath != null ? Icons.check_circle_outline : Icons.add_photo_alternate_outlined,
            color: filePath != null ? AppColors.success : AppColors.textSub,
            size: 28,
          ),
          const SizedBox(height: 6),
          Text(label, style: TextStyle(
              fontSize: 11,
              color: filePath != null ? AppColors.success : AppColors.textSub)),
        ],
      ),
    ),
  );
}

class _Field extends StatelessWidget {
  const _Field(
    this.controller,
    this.label, {
    required this.icon,
    this.keyboardType,
    this.obscure = false,
    this.toggleObscure,
    this.validator,
  });
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;
  final bool obscure;
  final VoidCallback? toggleObscure;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller:    controller,
    keyboardType:  keyboardType,
    obscureText:   obscure,
    validator:     validator,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      suffixIcon: toggleObscure != null
          ? IconButton(
              icon: Icon(obscure ? Icons.visibility_outlined
                  : Icons.visibility_off_outlined),
              onPressed: toggleObscure,
            )
          : null,
    ),
  );
}
