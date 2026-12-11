import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../../app/router/app_router.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../../app/theme/theme_provider.dart';
import '../../../../../core/constants/app_enums.dart';
import '../../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../../../features/profile/presentation/views/edit_profile_screen.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../widgets/change_password_sheet.dart';
import '../widgets/payment_info_sheet.dart';
import 'notification_settings_screen.dart';


class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateStreamProvider).value;
    if (user == null) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }

    final payment = user.payment;

    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt & Hồ sơ')),
      body: ListView(children: [
        _ProfileCard(user: user),
        const SizedBox(height: 8),

        const _SectionLabel('Giao diện'),
        _GroupCard(children: [_ThemeTile()]),
        const SizedBox(height: 8),

        const _SectionLabel('Tài khoản'),
        _GroupCard(children: [
          _NavTile(
            icon: Icons.person_outline,
            title: 'Chỉnh sửa hồ sơ',
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              builder: (_) => const EditProfileScreen(),
            ),
          ),
          const _ItemDivider(),
          _NavTile(
            icon: Icons.lock_outline,
            title: 'Đổi mật khẩu',
            onTap: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (_) => ChangePasswordSheet(user: user),
            ),
          ),
          const _ItemDivider(),
          _NavTile(
            icon: Icons.notifications_outlined,
            title: 'Thông báo',
            onTap: () => Navigator.push(context,
                MaterialPageRoute(
                    builder: (_) =>
                        NotificationSettingsScreen(user: user))),
          ),
        ]),
        const SizedBox(height: 8),

        if (user.isStudent) ...[
          const _SectionLabel('Thanh toán'),
          _GroupCard(children: [
            _NavTile(
              icon: Icons.receipt_long_outlined,
              title: 'Lịch sử thanh toán',
              onTap: () => context.push(AppRoutes.paymentHistory,
                  extra: user.id),
            ),
          ]),
          const SizedBox(height: 8),
        ],

        if (user.isTeacher) ...[
          const _SectionLabel('Thanh toán'),
          _GroupCard(children: [
            _NavTile(
              icon: Icons.account_balance_outlined,
              title: 'Tài khoản ngân hàng',
              subtitle: payment?.bankAccountNumber != null
                  ? '${payment?.bankName ?? ""} • ${payment?.bankAccountNumber}'
                  : 'Chưa thiết lập',
              onTap: () => showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                useSafeArea: true,
                builder: (_) => PaymentInfoSheet(user: user, payment: payment),
              ),
            ),
            const _ItemDivider(),
            _NavTile(
              icon: Icons.receipt_long_outlined,
              title: 'Lịch sử thu nhập',
              onTap: () => context.push(AppRoutes.teacherPayout,
                  extra: user.id),
            ),
          ]),
          const SizedBox(height: 8),
        ],

        if (user.isAdmin) ...[
          const _SectionLabel('Quản trị'),
          _GroupCard(children: [
            _NavTile(
              icon: Icons.approval_outlined,
              title: 'Duyệt khóa học',
              onTap: () => context.push(AppRoutes.adminCourseApproval),
            ),
            const _ItemDivider(),
            _NavTile(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Thanh toán lương GV',
              onTap: () => context.push(AppRoutes.adminPayout),
            ),
          ]),
          const SizedBox(height: 8),
        ],

        const _SectionLabel('Hỗ trợ'),
        _GroupCard(children: [
          _NavTile(
            icon: Icons.bug_report_outlined,
            title: 'Báo cáo lỗi',
            subtitle: 'Gửi phản hồi tới quản trị viên',
            onTap: () => _showBugReportSheet(context, user),
          ),
          const _ItemDivider(),
          const _NavTile(
            icon: Icons.info_outline,
            title: 'Phiên bản ứng dụng',
            trailing: Text('1.0.0',
                style: TextStyle(fontSize: 13, color: AppColors.textSub)),
          ),
        ]),
        const SizedBox(height: 24),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
              minimumSize: const Size(double.infinity, 50),
            ),
            onPressed: () => _confirmLogout(context, ref),
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Đăng xuất',
                style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(height: 32),
      ]),
    );
  }

  void _showBugReportSheet(BuildContext context, UserEntity user) {
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 20, right: 20, top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Báo cáo lỗi',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Mô tả lỗi bạn gặp phải, admin sẽ xem xét sớm.',
                style: TextStyle(fontSize: 13, color: AppColors.textSub)),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              maxLines: 5,
              decoration: const InputDecoration(
                hintText: 'Ví dụ: Khi bấm vào khóa học, app bị tắt...',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () async {
                  final text = controller.text.trim();
                  if (text.isEmpty) return;
                  try {
                    await FirebaseFirestore.instance
                        .collection('bug_reports')
                        .add({
                      'userId':      user.id,
                      'userEmail':   user.email,
                      'userName':    user.displayName,
                      'role':        user.role.name,
                      'message':     text,
                      'createdAt':   FieldValue.serverTimestamp(),
                      'status':      'open',
                    });
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Đã gửi báo cáo lỗi. Cảm ơn bạn!'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
                  } catch (e) {
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Gửi thất bại: $e'),
                          behavior: SnackBarBehavior.floating,
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  }
                },
                child: const Text('Gửi báo cáo'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmLogout(BuildContext ctx, WidgetRef ref) {
    showDialog(
      context: ctx,
      builder: (dCtx) => AlertDialog(
        title: const Text('Đăng xuất'),
        content: const Text('Bạn có chắc muốn đăng xuất không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
                minimumSize: const Size(80, 40)),
            onPressed: () async {
              Navigator.pop(dCtx);
              await ref.read(authViewModelProvider.notifier).logout();
              if (ctx.mounted) ctx.go(AppRoutes.login);
            },
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
  }
}

// ── Profile card ──────────────────────────────────────────────

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final color = user.role.color;
    return GestureDetector(
      onTap: () => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        builder: (_) => const EditProfileScreen(),
      ),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(children: [
          Stack(children: [
            CircleAvatar(
              radius: 30,
              backgroundColor: color.withValues(alpha: 0.15),
              backgroundImage: user.photoUrl != null
                  ? NetworkImage(user.photoUrl!) : null,
              child: user.photoUrl == null
                  ? Text(user.initials,
                  style: TextStyle(fontSize: 20,
                      fontWeight: FontWeight.w800, color: color))
                  : null,
            ),
            Positioned(
              right: 0, bottom: 0,
              child: Container(
                width: 22, height: 22,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Theme.of(context)
                        .colorScheme.surfaceContainerHighest,
                    width: 2,
                  ),
                ),
                child: const Icon(Icons.camera_alt,
                    color: Colors.white, size: 11),
              ),
            ),
          ]),
          const SizedBox(width: 14),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(user.displayName,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(user.email,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSub)),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(user.role.label,
                    style: TextStyle(
                        fontSize: 11,
                        color: color,
                        fontWeight: FontWeight.w600)),
              ),
            ],
          )),
          const Icon(Icons.chevron_right,
              color: AppColors.textSub, size: 20),
        ]),
      ),
    );
  }
}

// ── Theme tile ────────────────────────────────────────────────

class _ThemeTile extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(appThemeModeProvider);
    return ListTile(
      leading: Icon(
        mode == ThemeMode.dark
            ? Icons.dark_mode
            : mode == ThemeMode.light
            ? Icons.light_mode_outlined
            : Icons.brightness_auto,
        size: 20,
      ),
      trailing: SegmentedButton<ThemeMode>(
        style: const ButtonStyle(
            visualDensity: VisualDensity(horizontal: -3, vertical: -2)),
        segments: const [
          ButtonSegment(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode, size: 15)),
          ButtonSegment(
              value: ThemeMode.system,
              icon: Icon(Icons.brightness_auto, size: 15)),
          ButtonSegment(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode, size: 15)),
        ],
        selected: {mode},
        onSelectionChanged: (v) =>
            ref.read(appThemeModeProvider.notifier).setMode(v.first),
      ),
    );
  }
}

// ── Shared UI components ──────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 4, 16, 6),
    child: Text(text,
        style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.textSub,
            letterSpacing: 0.4)),
  );
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(children: children),
  );
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });
  final IconData     icon;
  final String       title;
  final String?      subtitle;
  final Widget?      trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: Icon(icon, size: 20, color: AppColors.textSecondary),
    title: Text(title, style: const TextStyle(fontSize: 14)),
    subtitle: subtitle != null
        ? Text(subtitle!,
        style: const TextStyle(
            fontSize: 12, color: AppColors.textSub))
        : null,
    trailing: trailing ??
        (onTap != null
            ? const Icon(Icons.chevron_right,
            size: 18, color: AppColors.textSub)
            : null),
    contentPadding:
    const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    minLeadingWidth: 20,
  );
}

class _ItemDivider extends StatelessWidget {
  const _ItemDivider();

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    indent: 52,
    color: Theme.of(context).dividerColor,
  );
}