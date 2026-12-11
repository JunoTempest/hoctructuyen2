// test_ipn.js — Simulate VNPay IPN gọi vào Cloud Function
// Chạy: node test_ipn.js
//
// Lưu ý: script này ký trên raw values (không encode) — đúng chuẩn VNPay
// CF cũng verify trên raw values (req.query đã decode sẵn bởi Express)

const crypto = require('crypto');
const https  = require('https');

const HASH_SECRET = process.env.VNP_HASH_SECRET; // set trước khi chạy: VNP_HASH_SECRET=... node test_ipn.js
const IPN_URL     = 'https://us-central1-hoctructuyen-b340a.cloudfunctions.net/vnpayIPN';

// ── Thay paymentId này bằng doc đang pending trong Firestore ──
const PAYMENT_ID  = 'V4ZRuuXjAyoQ3OPlksvu';
const AMOUNT      = 1000000;

const params = {
  vnp_Amount:            (AMOUNT * 100).toString(),
  vnp_BankCode:          'NCB',
  vnp_BankTranNo:        'VNP' + Date.now(),
  vnp_CardType:          'ATM',
  vnp_OrderInfo:         'Thanh toan khoa hoc',
  vnp_PayDate:           '20260414163000',
  vnp_ResponseCode:      '00',
  vnp_TmnCode:           'H2WP1101',
  vnp_TransactionNo:     '99999999',
  vnp_TransactionStatus: '00',
  vnp_TxnRef:            PAYMENT_ID,
  vnp_Version:           '2.1.0',
};

// Ký trên raw values — Express sẽ decode URL params trước khi req.query nhận
const sortedKeys = Object.keys(params).sort();
const signStr    = sortedKeys.map(k => `${k}=${params[k]}`).join('&');
const secureHash = crypto
  .createHmac('sha512', HASH_SECRET)
  .update(Buffer.from(signStr, 'utf-8'))
  .digest('hex'); // lowercase

// Build URL với encoded values
const encodedQuery = sortedKeys
  .map(k => `${k}=${encodeURIComponent(params[k])}`)
  .join('&');
const fullUrl = IPN_URL + '?' + encodedQuery + '&vnp_SecureHash=' + secureHash;
const url     = new URL(fullUrl);

console.log('📤 Gửi IPN tới:', IPN_URL);
console.log('📦 paymentId  :', PAYMENT_ID);
console.log('💰 amount     :', AMOUNT);
console.log('🔑 signStr    :', signStr.substring(0, 120) + '...');
console.log('');

const req = https.get({
  hostname: url.hostname,
  path:     url.pathname + url.search,
  method:   'GET',
}, (response) => {
  let data = '';
  response.on('data', chunk => data += chunk);
  response.on('end', () => {
    console.log('✅ Response từ Cloud Function:');
    try {
      const json = JSON.parse(data);
      console.log(JSON.stringify(json, null, 2));
      if      (json.RspCode === '00') console.log('\n🎉 IPN thành công! Kiểm tra Firestore: status = completed, enrollment = confirmed.');
      else if (json.RspCode === '97') console.log('\n❌ Sai chữ ký — kiểm tra HASH_SECRET và deploy lại functions.');
      else if (json.RspCode === '01') console.log('\n⚠️  Order not found — sửa PAYMENT_ID.');
      else if (json.RspCode === '02') console.log('\n✅ Order đã completed rồi trước đó.');
      else if (json.RspCode === '04') console.log('\n⚠️  Số tiền không khớp — sửa AMOUNT.');
      else console.log('\n⚠️  RspCode:', json.RspCode, '—', json.Message);
    } catch {
      console.log('Raw response:', data.substring(0, 500));
    }
  });
});

req.on('error', err => console.error('❌ Lỗi kết nối:', err.message));