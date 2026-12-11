import '../../domain/entities/payment_info_entity.dart';

class PaymentInfoModel {
  const PaymentInfoModel({
    this.bankAccountNumber,
    this.bankAccountName,
    this.bankName,
    this.bankQrUrl,
  });

  final String? bankAccountNumber;
  final String? bankAccountName;
  final String? bankName;
  final String? bankQrUrl;

  factory PaymentInfoModel.fromMap(Map<String, dynamic> d) {
    return PaymentInfoModel(
      bankAccountNumber: d['bankAccountNumber'],
      bankAccountName: d['bankAccountName'],
      bankName: d['bankName'],
      bankQrUrl: d['bankQrUrl'],
    );
  }

  Map<String, dynamic>? toMap() => {
    if (bankAccountNumber != null)
      'bankAccountNumber': bankAccountNumber,
    if (bankAccountName != null)
      'bankAccountName': bankAccountName,
    if (bankName != null) 'bankName': bankName,
    if (bankQrUrl != null) 'bankQrUrl': bankQrUrl,
  };

  PaymentInfoEntity toEntity() => PaymentInfoEntity(
    bankAccountNumber: bankAccountNumber,
    bankAccountName: bankAccountName,
    bankName: bankName,
    bankQrUrl: bankQrUrl,
  );
}