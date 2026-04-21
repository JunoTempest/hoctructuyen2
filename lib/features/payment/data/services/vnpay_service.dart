// lib/features/payment/data/services/vnpay_service.dart
//
// FIX: Lỗi "Sai chữ ký" xảy ra vì hash được tính trên raw string
// nhưng URL lại encode khác → VNPay tính lại hash không khớp.
//
// ĐÚNG (theo library chính thức vnpay npm + PHP mẫu của VNPay):
//   1. Encode từng value bằng Uri.encodeQueryComponent (space → '+')
//   2. Build queryStr từ encoded params
//   3. Hash TRÊN CHÍNH ENCODED QUERY STRING ĐÓ
//   4. URL = baseUrl?queryStr&vnp_SecureHash=hash

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

class VNPayService {
  static const _tmnCode    = 'H2WP1101';
  static const _hashSecret = 'Q3H0ZRI5Q99QPO8ADP9PHPWJOXQYQSOF';
  static const _vnpUrl     = 'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html';

  static String buildPaymentUrl({
    required String txnRef,
    required double amount,
    required String orderInfo,
    required String returnUrl,
    String ipAddr = '127.0.0.1',
  }) {
    final now        = DateTime.now().toUtc().add(const Duration(hours: 7));
    final createDate = DateFormat('yyyyMMddHHmmss').format(now);
    final expireDate = DateFormat('yyyyMMddHHmmss')
        .format(now.add(const Duration(minutes: 15)));
    final amountInt  = (amount * 100).toInt();

    final params = <String, String>{
      'vnp_Amount':     amountInt.toString(),
      'vnp_Command':    'pay',
      'vnp_CreateDate': createDate,
      'vnp_CurrCode':   'VND',
      'vnp_ExpireDate': expireDate,
      'vnp_IpAddr':     ipAddr,
      'vnp_Locale':     'vn',
      'vnp_OrderInfo':  _toAscii(orderInfo),
      'vnp_OrderType':  'other',
      'vnp_ReturnUrl':  returnUrl,
      'vnp_TmnCode':    _tmnCode,
      'vnp_TxnRef':     txnRef,
      'vnp_Version':    '2.1.0',
    };

    final sortedKeys = params.keys.toList()..sort();

    // BƯỚC 1: Encode từng value bằng Uri.encodeQueryComponent
    // Uri.encodeQueryComponent: space → '+' (giống URLSearchParams của JS / http_build_query của PHP)
    // Đây là chuẩn application/x-www-form-urlencoded mà VNPay sử dụng
    final queryStr = sortedKeys
        .map((k) => '$k=${Uri.encodeQueryComponent(params[k]!)}')
        .join('&');

    // BƯỚC 2: Hash TRÊN ENCODED QUERY STRING (không phải raw string)
    // Giống hệt library chính thức: hash(URLSearchParams.toString())
    final hmac       = Hmac(sha512, utf8.encode(_hashSecret));
    final secureHash = hmac.convert(utf8.encode(queryStr)).toString();

    debugPrint('[VNPay] queryStr (to hash): $queryStr');
    debugPrint('[VNPay] secureHash: $secureHash');

    // BƯỚC 3: Append secureHash vào URL
    return '$_vnpUrl?$queryStr&vnp_SecureHash=$secureHash';
  }

  static String _toAscii(String s) => s
      .replaceAll(RegExp(r'[àáạảãăắặẳẵằâấậẩẫ]'), 'a')
      .replaceAll(RegExp(r'[ÀÁẠẢÃĂẮẶẲẴẰÂẤẬẨẪ]'), 'A')
      .replaceAll(RegExp(r'[èéẹẻẽêếệểễề]'), 'e')
      .replaceAll(RegExp(r'[ÈÉẸẺẼÊẾỆỂỄỀ]'), 'E')
      .replaceAll(RegExp(r'[ìíịỉĩ]'), 'i')
      .replaceAll(RegExp(r'[òóọỏõôốộổỗồơớợởỡờ]'), 'o')
      .replaceAll(RegExp(r'[ÒÓỌỎÕÔỐỘỔỖỒƠỚỢỞỠỜ]'), 'O')
      .replaceAll(RegExp(r'[ùúụủũưứựửữừ]'), 'u')
      .replaceAll(RegExp(r'[ÙÚỤỦŨƯỨỰỬỮỪ]'), 'U')
      .replaceAll(RegExp(r'[ỳýỵỷỹ]'), 'y')
      .replaceAll('đ', 'd').replaceAll('Đ', 'D')
      .replaceAll(RegExp(r'[^\x00-\x7F]'), '');
}