const crypto = require('crypto');
const qs = require('qs');

const tmnCode    = 'H2WP1101';
const hashSecret = process.env.VNP_HASH_SECRET; // set trước khi chạy: VNP_HASH_SECRET=... node test_vnpay.js
const vnpUrl     = 'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html';

const date = new Date();
const pad  = n => String(n).padStart(2, '0');
const createDate = `${date.getFullYear()}${pad(date.getMonth()+1)}${pad(date.getDate())}${pad(date.getHours())}${pad(date.getMinutes())}${pad(date.getSeconds())}`;

let params = {
    vnp_Version:    '2.1.0',
    vnp_Command:    'pay',
    vnp_TmnCode:    tmnCode,
    vnp_Locale:     'vn',
    vnp_CurrCode:   'VND',
    vnp_TxnRef:     'test001',
    vnp_OrderInfo:  'Thanh toan test',
    vnp_OrderType:  'other',
    vnp_Amount:     40000000,
    vnp_ReturnUrl:  'https://hoctructuyen.app/payment/return',
    vnp_IpAddr:     '127.0.0.1',
    vnp_CreateDate: createDate,
};

const sorted = Object.keys(params).sort().reduce((r, k) => (r[k]=params[k], r), {});
const signData = Object.entries(sorted).map(([k,v]) => `${k}=${v}`).join('&');
const signed = crypto.createHmac('sha512', hashSecret).update(signData).digest('hex');

const query = Object.entries(sorted).map(([k,v]) => `${k}=${encodeURIComponent(v)}`).join('&');
console.log(vnpUrl + '?' + query + '&vnp_SecureHash=' + signed);