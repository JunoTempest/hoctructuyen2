class PaymentInfoEntity {
  const PaymentInfoEntity({
    this.bankAccountNumber,
    this.bankAccountName,
    this.bankName,
    this.bankQrUrl,
  });

  final String? bankAccountNumber;
  final String? bankAccountName;
  final String? bankName;
  final String? bankQrUrl;
}