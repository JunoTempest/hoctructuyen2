// test_ipn.js — Simulate VNPay IPN gọi vào Cloud Function
// Chạy: node test_ipn.js
const crypto = require('crypto');
const https  = require('https');

const HASH_SECRET = 'Q3H0ZRI5Q99QPO8ADP9PHPWJOXQYQSOF';
const IPN_URL     = 'https://us-central1-hoctructuyen-b340a.cloudfunctions.net/vnpayIPN';

// ── Thay paymentId này bằng bất kỳ doc đang pending trong Firestore ──
const PAYMENT_ID  = 'VbH7jxoVOcuqYS9yDpFs';
const AMOUNT      = 10000000;

const params = {
  vnp_Amount:          (AMOUNT * 100).toString(),
  vnp_BankCode:        'NCB',
  vnp_BankTranNo:      'VNP' + Date.now(),
  vnp_CardType:        'ATM',
  vnp_OrderInfo:       'Thanh toan khoa hoc',
  vnp_PayDate:         '20260414163000',
  vnp_ResponseCode:    '00',
  vnp_TmnCode:         'H2WP1101',
  vnp_TransactionNo:   '99999999',
  vnp_TransactionStatus: '00',
  vnp_TxnRef:          PAYMENT_ID,
  vnp_Version:         '2.1.0',
};

// Tính chữ ký đúng chuẩn (raw join, không encode)
const sortedKeys = Object.keys(params).sort();
const queryStr   = sortedKeys.map(k => `${k}=${params[k]}`).join('&');
const secureHash = crypto.createHmac('sha512', HASH_SECRET)
  .update(Buffer.from(queryStr, 'utf-8'))
  .digest('hex');

const fullQuery = queryStr + '&vnp_SecureHash=' + secureHash;
const url       = new URL(IPN_URL + '?' + fullQuery);

console.log('📤 Gửi IPN tới:', IPN_URL);
console.log('📦 paymentId:', PAYMENT_ID);
console.log('💰 amount:', AMOUNT);
console.log('');

const req = https.get({
  hostname: url.hostname,
  path:     url.pathname + url.search,
  method:   'GET',
}, (res) => {
  let data = '';
  res.on('data', chunk => data += chunk);
  res.on('end', () => {
    console.log('✅ Response từ Cloud Function:');
    try {
      const json = JSON.parse(data);
      console.log(JSON.stringify(json, null, 2));
      if (json.RspCode === '00') {
        console.log('\n🎉 IPN thành công! Kiểm tra Firestore xem status = completed chưa.');
      } else if (json.RspCode === '97') {
        console.log('\n❌ Sai chữ ký — deploy lại functions.');
      } else if (json.RspCode === '01') {
        console.log('\n⚠️  Order not found — paymentId không đúng.');
      } else if (json.RspCode === '02') {
        console.log('\n✅ Order đã completed rồi trước đó.');
      } else if (json.RspCode === '04') {
        console.log('\n⚠️  Số tiền không khớp — sửa AMOUNT cho đúng.');
      } else {
        console.log('\n⚠️  RspCode:', json.RspCode, '—', json.Message);
      }
    } catch {
      console.log('Raw response:', data);
    }
  });
});

req.on('error', err => {
  console.error('❌ Lỗi kết nối:', err.message);
});