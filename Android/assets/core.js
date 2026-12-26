'use strict';
const $ = (s) => document.querySelector(s),
  $$ = (s) => Array.from(document.querySelectorAll(s)),
  now = () => Date.now();
const esc = (x) =>
  String(x ?? '').replace(
    /[&<>"']/g,
    (c) => ({ '<': '&lt;', '>': '&gt;', '&': '&amp;', '"': '&quot;', "'": '&#39;' })[c],
  );
const enc = new TextEncoder(),
  dec = new TextDecoder(),
  random = (n) => crypto.getRandomValues(new Uint8Array(n));
const bytes = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));
function b64(a) {
  a = new Uint8Array(a);
  let s = '';
  for (let i = 0; i < a.length; i += 8192) s += String.fromCharCode(...a.subarray(i, i + 8192));
  return btoa(s);
}
const uid = () => Array.from(random(16), (n) => n.toString(16).padStart(2, '0')).join('');
const need = (v, msg = '文件内容不完整，已停止操作') => {
  if (!v) throw new Error(msg);
};
async function derive(pass, salt, exportable=false) {
  const base = await crypto.subtle.importKey('raw', enc.encode(pass), 'PBKDF2', false, ['deriveKey']);
  return crypto.subtle.deriveKey(
    { name: 'PBKDF2', hash: 'SHA-256', iterations: 600000, salt: bytes(salt) },
    base,
    { name: 'AES-GCM', length: 256 },
    exportable,
    ['encrypt', 'decrypt'],
  );
}
async function seal(data, key, salt) {
  const iv = random(12),
    ct = await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, enc.encode(JSON.stringify(data)));
  return { format: 'mimaji-1', salt, iv: b64(iv), ct: b64(ct) };
}
async function unseal(box, key) {
  try {
    return JSON.parse(
      dec.decode(
        await crypto.subtle.decrypt({ name: 'AES-GCM', iv: bytes(box.iv) }, key, bytes(box.ct)),
      ),
    );
  } catch {
    throw Error('主密码不正确，或文件已损坏');
  }
}
const types = [
  '登录账号',
  'API 与令牌',
  '服务密钥',
  '组网与隧道',
  '内网服务',
  '域名资产',
  '邮箱资产',
  '生成的密码',
  '其他资料',
  '安全笔记',
  '无线网络',
  '银行卡',
];
function empty() {
  return {
    uid: uid(),
    platform: '',
    icon: '',
    name: '',
    user: '',
    pass: '',
    kind: types[0],
    group: '',
    totp: '',
    tags: '',
    expires: '',
    link: '',
    linkTitle: '',
    note: '',
    state: '',
    fav: false,
    fields: [],
    legacyRaw: '',
    refs: [],
    history: [],
    changed: 0,
    used: 0,
    trash: 0,
  };
}
function normalize(obj) {
  need(Array.isArray(obj?.rows));
  const seen = new Set();
  const rows = obj.rows.map((x) => {
    need(x && typeof x === 'object');
    const r = empty();
    for (const k of Object.keys(r)) {
      if (x[k] == null) continue;
      if (Array.isArray(r[k])) {
        need(Array.isArray(x[k]));
        r[k] = x[k].map((f) => {
          need(f && typeof f.value === 'string');
          return { name: String(f.name ?? ''), value: f.value, secret: f.secret !== false };
        });
      } else if (typeof r[k] === 'string') r[k] = String(x[k]);
      else if (typeof r[k] === 'number') {
        need(Number.isSafeInteger(x[k]) && x[k] >= 0);
        r[k] = x[k];
      } else r[k] = x[k] === true;
    }
    need(/^[\w-]{1,80}$/.test(r.uid) && !seen.has(r.uid), '记录编号缺失或重复');
    seen.add(r.uid);
    if (!types.includes(r.kind)) r.kind = '其他资料';
    return r;
  });
  return {
    rows,
    timeout: [1, 5, 10, 15, 30].includes(obj.timeout) ? obj.timeout : 5,
    privacy: !!obj.privacy,
  };
}
async function parseBackup(file, pass) {
  need(file && file.size > 0 && file.size <= 20 * 1024 * 1024, '请选择 20 MB 以内的加密备份或钥集 HTML');
  let s = (await file.text()).trim(),
    x;
  let match = s.match(
    /<script\s+id=["']seed["']\s+type=["']application\/json["']\s*>([^<]+)<\/script>/i,
  );
  try {
    x = JSON.parse(match ? match[1] : s);
  } catch {
    throw Error('无法识别文件，请选择原版加密网页或加密备份');
  }
  need(x?.format === 'mimaji-1' || x?.enc === 1, '只接受加密的密码集备份或钥集网页');
  need(pass, '请输入该文件的原主密码');
  return normalize(await unseal(x, await derive(pass, x.salt)));
}
function generate(n = 20, symbol = true) {
  const sets = ['abcdefghijkmnopqrstuvwxyz', 'ABCDEFGHJKLMNPQRSTUVWXYZ', '23456789'];
  if (symbol) sets.push('!@#$%&*+-=?_');
  function rand(k) {
    let x;
    do {
      x = random(1)[0];
    } while (x >= 256 - (256 % k));
    return x % k;
  }
  let pick = (s) => s[rand(s.length)],
    t = sets.map(pick);
  while (t.length < n) t.push(pick(sets.join('')));
  for (let i = n - 1; i > 0; i--) {
    let j = rand(i + 1);
    [t[i], t[j]] = [t[j], t[i]];
  }
  return t.join('');
}
function issues(d, rows) {
  const a = [];
  if (d.pass && d.pass.length < 12) a.push('密码少于 12 位');
  if (d.pass && rows.some((x) => !x.trash && x.uid !== d.uid && x.pass === d.pass))
    a.push('重复使用密码');
  if (d.totp)
    try {
      otpConfig(d.totp);
    } catch {
      a.push('验证码密钥无效');
    }
  if (d.tags.includes('待补密码') && !d.pass) a.push('待补密码');
  if (d.expires) {
    const n = (new Date(d.expires + 'T00:00:00') - new Date().setHours(0, 0, 0, 0)) / 86400000;
    if (n <= 7) a.push(n < 0 ? '已过期' : '即将到期');
  }
  return a;
}
function demoData() {
  const examples = [
    [
      'Apple',
      'lin@example.com',
      '个人',
      'apple.com',
      true,
      '个人 Apple 账户，用于 iCloud 与 App Store。',
    ],
    ['微信', 'lin_sky', '个人', 'weixin.qq.com', true, ''],
    ['腾讯云', 'lin@example.com', '工作', 'cloud.tencent.com', false, ''],
    ['阿里云', 'lin.work@example.com', '工作', 'aliyun.com', false, ''],
    ['支付宝', 'lin@example.com', '个人', 'alipay.com', false, ''],
    ['GitHub', 'lin-dev', '工作', 'github.com', true, '个人开发账号'],
    ['Google', 'lin.work@example.com', '工作', 'accounts.google.com', false, ''],
    ['Figma', 'lin.design@example.com', '工作', 'figma.com', true, ''],
    ['Notion', 'lin@example.com', '个人', 'notion.so', false, ''],
    ['Netflix', 'lin.home@example.com', '家庭', 'netflix.com', false, ''],
    ['Spotify', 'lin.music@example.com', '个人', 'spotify.com', false, ''],
    ['Docker', 'lin-dev', '工作', 'hub.docker.com', false, ''],
    ['Cloudflare', 'lin@example.com', '工作', 'cloudflare.com', false, ''],
    ['Discord', 'lin_studio', '个人', 'discord.com', false, ''],
    ['Vercel', 'lin.work@example.com', '工作', 'vercel.com', false, ''],
    ['家庭 NAS', 'lin', '家庭', 'nas.example.org', true, ''],
  ];
  return {
    timeout: 5,
    privacy: false,
    rows: examples.map(([platform, user, group, link, fav, note], i) => ({
      ...empty(),
      platform,
      user,
      group,
      link: 'https://' + link,
      fav,
      note,
      pass: i === 5 || i === 8 ? 'SampleOnly' : generate(),
      changed: now() - (i + 1) * 86400000,
      totp: [0, 1, 2, 4].includes(i) ? 'JBSWY3DPEHPK3PXP' : '',
    })),
  };
}
function otpConfig(src) {
  let s = src.trim(),
    algo = 'SHA1',
    period = 30,
    digits = 6;
  if (/^otpauth:\/\//i.test(s)) {
    let u = new URL(s);
    if (u.hostname !== 'totp') throw Error();
    s = u.searchParams.get('secret') || '';
    algo = (u.searchParams.get('algorithm') || algo).toUpperCase().replace('-', '');
    digits = Number(u.searchParams.get('digits') || 6);
    period = Number(u.searchParams.get('period') || 30);
  }
  if (
    !['SHA1', 'SHA256', 'SHA512'].includes(algo) ||
    ![6, 8].includes(digits) ||
    !Number.isInteger(period) ||
    period < 10 ||
    period > 300
  )
    throw Error();
  s = s.toUpperCase().replace(/[\s-]/g, '').replace(/=+$/, '');
  let bits = 0,
    v = 0,
    out = [];
  for (let ch of s) {
    let n = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'.indexOf(ch);
    if (n < 0) throw Error();
    v = (v << 5) | n;
    bits += 5;
    if (bits >= 8) {
      bits -= 8;
      out.push((v >> bits) & 255);
    }
  }
  if (out.length < 1 || [1, 3, 6].includes(s.length % 8)) throw Error();
  return { secret: new Uint8Array(out), hash: algo.replace('SHA', 'SHA-'), digits, period };
}
async function otp(src, time = now()) {
  let c = otpConfig(src),
    a = new ArrayBuffer(8);
  new DataView(a).setBigUint64(0, BigInt(Math.floor(time / (c.period * 1000))));
  let k = await crypto.subtle.importKey('raw', c.secret, { name: 'HMAC', hash: c.hash }, false, [
    'sign',
  ]);
  let sig = new Uint8Array(await crypto.subtle.sign('HMAC', k, a));
  let n = new DataView(sig.buffer).getUint32(sig.at(-1) & 15) & 0x7fffffff;
  return String(n % 10 ** c.digits).padStart(c.digits, '0');
}
