import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Tạo link thanh toán VNPay qua Cloud Function `createVnpayUrl`.
/// Mã bí mật VNPay và số tiền đều do server quyết định, app không giữ key.
class VNPayService {
  const VNPayService._();

  static Future<String> createPaymentUrl(String paymentId) async {
    try {
      final res = await FirebaseFunctions.instance
          .httpsCallable('createVnpayUrl')
          .call<Map<String, dynamic>>({'paymentId': paymentId});
      final url = res.data['url'] as String?;
      if (url == null || url.isEmpty) {
        throw Exception('Không tạo được link thanh toán');
      }
      debugPrint('[VNPay] ✅ URL created | txnRef=$paymentId');
      return url;
    } on FirebaseFunctionsException catch (e) {
      debugPrint('[VNPay] ❌ ${e.code}: ${e.message}');
      throw Exception(e.message ?? 'Không tạo được link thanh toán');
    }
  }
}
