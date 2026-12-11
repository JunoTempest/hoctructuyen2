// lib/features/payment/presentation/widgets/payment_widgets.dart
//
// Widget nhỏ tái dùng trong toàn bộ payment feature.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// ── Màu sắc chung ────────────────────────────────────────────

const _kBg     = Color(0xFF0a0f1e);
const _kSurface = Color(0xFF1e293b);
const _kBorder  = Color(0xFF334155);
const _kBlue    = Color(0xFF3b82f6);
const _kGreen   = Color(0xFF16a34a);
const _kAmber   = Color(0xFFF59E0B);

// ── AppBar dùng chung ─────────────────────────────────────────

PreferredSizeWidget paymentAppBar(String title) => AppBar(
  backgroundColor: const Color(0xFF080e1d),
  title: Text(title, style: const TextStyle(color: Colors.white, fontSize: 16)),
  iconTheme: const IconThemeData(color: Colors.white),
);

// ── Loading / Error / Empty ───────────────────────────────────

class PaymentLoading extends StatelessWidget {
  const PaymentLoading({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator(color: _kBlue));
}

class PaymentError extends StatelessWidget {
  const PaymentError(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Center(
      child: Text('Lỗi: $message', style: const TextStyle(color: Colors.white54)));
}

class PaymentEmpty extends StatelessWidget {
  const PaymentEmpty({super.key, required this.icon, required this.message, this.subtitle});
  final IconData icon;
  final String message;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, color: Colors.white24, size: 48),
        const SizedBox(height: 12),
        Text(message, style: const TextStyle(color: Colors.white38, fontSize: 14)),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: const TextStyle(color: Colors.white24, fontSize: 11)),
        ],
      ]));
}

// ── Status badge ─────────────────────────────────────────────

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(label, style: TextStyle(
        color: color, fontSize: 10, fontWeight: FontWeight.w600)),
  );
}

// ── Info chip ─────────────────────────────────────────────────

class InfoChip extends StatelessWidget {
  const InfoChip({super.key, required this.icon, required this.label, required this.color});
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 11, color: color),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(
          color: color, fontSize: 10, fontWeight: FontWeight.w500)),
    ]),
  );
}

// ── Info row (label + value, optional copy) ──────────────────

class InfoRow extends StatelessWidget {
  const InfoRow(
    this.label, this.value, {
    super.key,
    this.highlight = false,
    this.copyable  = false,
    this.maxLines  = 1,
  });
  final String label, value;
  final bool highlight, copyable;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 108,
        child: Text(label,
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ),
      Expanded(
        child: Text(value,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: highlight ? _kGreen : Colors.white70,
              fontSize: 11,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.normal,
            )),
      ),
      if (copyable)
        GestureDetector(
          onTap: () {
            Clipboard.setData(ClipboardData(text: value));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Đã sao chép'),
              duration: Duration(seconds: 1),
              behavior: SnackBarBehavior.floating,
            ));
          },
          child: const Padding(
            padding: EdgeInsets.only(left: 6),
            child: Icon(Icons.copy_outlined, size: 13, color: Colors.white38),
          ),
        ),
    ]),
  );
}

// ── Surface card container ────────────────────────────────────

class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor = _kBorder,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color borderColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: _kSurface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: borderColor),
    ),
    child: child,
  );
}

// ── Currency formatter helper ─────────────────────────────────

String formatVnd(double amount) {
  final n = amount.toInt();
  return '${n.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
}

// ── Exported color constants for views ───────────────────────

const kPayBg      = _kBg;
const kPaySurface = _kSurface;
const kPayBorder  = _kBorder;
const kPayBlue    = _kBlue;
const kPayGreen   = _kGreen;
const kPayAmber   = _kAmber;
