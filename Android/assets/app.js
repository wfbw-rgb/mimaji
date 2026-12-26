'use strict';
const root = $('#shell'),
  sheet = $('#sheet'),
  mobile = matchMedia(
    '(max-width:760px), (max-width:1024px) and (max-height:560px) and (pointer:coarse)',
  ),
  preview = location.protocol === 'file:';
let db = null,
  key = null,
  salt = '',
  etag = '',
  demo = false,
  mode = 'all',
  selected = '',
  q = '',
  ordering = 'new',
  opened = false,
  sync = '已同步',
  busy = false,
  epoch = 0,
  last = now(),
  dirty = false,
  modalFn,
  failed = null,
  toastTimer,
  refreshing = false;
let eventLog = [];
try {
  const saved = JSON.parse(localStorage.getItem('mimaji-event-log') || '[]');
  if (Array.isArray(saved)) eventLog=saved.filter(x=>x && typeof x.type==='string').slice(0,300);
} catch {}
function logEvent(type, result = '成功') {
  eventLog.unshift({ time: new Date().toISOString(), type, result });
  eventLog = eventLog.slice(0, 300);
  try { localStorage.setItem('mimaji-event-log', JSON.stringify(eventLog)); } catch {}
}
function showEventLog() {
  modal('操作及登录日志', eventLog.length ? eventLog.map(x => info(esc(new Date(x.time).toLocaleString('zh-CN')) + ' · ' + esc(x.type) + ' · ' + esc(x.result))).join('') : info('暂时没有日志记录。日志只保存事件、时间和结果。'), action('close', '关闭', 'secondary') + action('clearLog', '清空日志', 'danger'));
}
const I = (name, size = 19) =>
  `<svg class="ico" aria-hidden="true" viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${icons[name] || icons.KeyRound}</svg>`;
const btn = (a, icon, title, style = 'ib', v = '', txt = '') =>
  `<button type="button" data-a="${a}" data-v="${esc(v)}" title="${esc(title)}" aria-label="${esc(title)}" class="${style}">${icon ? I(icon) : ''}${txt ? '<span>' + esc(txt) + '</span>' : ''}</button>`;
const action = (a, t, cls = 'primary', icon = '', v = '') => btn(a, icon, t, cls, v, t);
let maskOverride=null;
const isHidden=()=>maskOverride ?? db.privacy;
const privacyButton = () =>
  btn('togglePrivacy', isHidden() ? 'Eye' : 'EyeOff', isHidden() ? '显示全部' : '隐藏全部', 'ib privacy-toggle');
const recent = new Map();
const mark = `<img class="mark" src="logo.svg" alt="">`;
const label = (r) => r.platform || r.name || '未命名';
const sub = (r) => (r.name && r.platform !== r.name ? r.name : r.user || r.group || r.kind);
const date = (t) =>
  t ? new Date(t).toLocaleDateString('zh-CN', { year: 'numeric', month: 'long', day: 'numeric' }) : '';
const cur = () => db?.rows.find((r) => r.uid === selected);
const legacyInfoCount = () =>
  db?.rows.filter(
    (r) =>
      String(r.legacyRaw ?? '').trim() ||
      r.refs?.some((x) => String(x?.value ?? '').trim()),
  ).length ?? 0;
const palette = {
  github: '#20232c',
  apple: '#16181f',
  notion: '#20232c',
  figma: '#202124',
  netflix: '#141414',
  spotify: '#15bb67',
  vercel: '#141414',
  discord: '#5865f2',
  docker: '#1389f6',
  cloudflare: '#ff902b',
  openai: '#13a584',
  steam: '#254579',
  icloud: '#2089ff',
  telegram: '#289de3',
  instagram: '#eb4f7d',
  wechat: '#18bf60',
  youtube: '#fb1924',
  gmail: '#e94235',
  facebook: '#1877f2',
  bilibili: '#f57499',
  x: '#101010',
};
function tile(r) {
  const k = identify(r);
  const meta = catalog[k];
  let bg =
    palette[k] ||
    meta?.[1] ||
    ['#5580fa', '#8e68ec', '#1cb1a5', '#f88a57', '#4995e7'][label(r).codePointAt(0) % 5] ||
    '#4091fb';
  let js = meta
    ? '<svg viewBox="0 0 24 24">' +
      (Array.isArray(meta[2])
        ? meta[2]
            .map(([fill, d]) => '<path fill="' + fill + '" fill-rule="evenodd" d="' + d + '"/>')
            .join('')
        : '<path fill="currentColor" d="' + meta[2] + '"/>') +
      '</svg>'
    : esc(Array.from(label(r))[0].toUpperCase());
  if (meta?.[3])
    js =
      '<svg viewBox="0 0 24 24" aria-hidden="true"><text x="12" y="19" text-anchor="middle" fill="white" font-family="sans-serif" font-size="' +
      (meta[3].length === 3 ? 12 : meta[3].length === 2 ? 15 : 20) +
      '" font-weight="700">' +
      esc(meta[3]) +
      '</text></svg>';
  if (!meta && r.kind === '生成的密码') {
    bg = '#8152ec';
    js = I('Dices', 24);
  }
  if (k === 'google') {
    bg = 'white';
    js =
      '<svg viewBox="0 0 24 24"><path fill="#4285f4" d="M22.6 12.25q0-1.1-.21-2.25H12v4.26h5.94a5.1 5.1 0 0 1-2.2 3.34v2.76h3.56q3.3-3 3.3-8.11"/><path fill="#34a853" d="M12 23q4.4 0 7.3-2.64l-3.56-2.76q-1.49 1.02-3.74 1.02a6.6 6.6 0 0 1-6.16-4.56H2.16v2.84A11 11 0 0 0 12 23"/><path fill="#fbbc05" d="M5.84 14.06a6.6 6.6 0 0 1 0-4.12V7.1H2.16a11 11 0 0 0 0 9.8z"/><path fill="#ea4335" d="M12 5.38q2.6 0 4.21 1.64l3.15-3.15A10.6 10.6 0 0 0 12 1a11 11 0 0 0-9.84 6.1l3.68 2.84A6.6 6.6 0 0 1 12 5.38"/></svg>';
  }
  if (k === 'figma')
    js =
      '<svg viewBox="0 0 24 24"><path fill="#f24e1e" d="M12 0H8a4 4 0 000 8h4z"/><path fill="#ff7262" d="M12 0h4a4 4 0 010 8h-4z"/><path fill="#a259ff" d="M12 8H8a4 4 0 000 8h4z"/><circle fill="#1abcfe" cx="16" cy="12" r="4"/><path fill="#0acf83" d="M12 16H8a4 4 0 104 4z"/></svg>';
  if (k === 'notion') bg = 'white';
  if (!k && label(r).toLowerCase().includes('nas')) js = I('HardDrive', 26);
  return `<span class="tile" style="--bg:${bg};color:${k === 'netflix' ? '#ed1023' : bg === 'white' ? '#17181b' : 'white'}">${js}</span>`;
}
function toast(msg) {
  let t = $('#notice');
  (sheet.open ? sheet : document.body).append(t);
  t.textContent = msg;
  t.className = 'show';
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => {
    t.className = '';
    t.textContent = '';
  }, 2700);
}
function dismiss(force = false) {
  if (!force && dirty && !confirm('放弃尚未保存的编辑？')) return false;
  dirty = false;
  resetDrag();
  editorSource = null;
  document.body.append($('#notice'));
  if (!force && layers.length) {
    const prev = layers.pop();
    sheet.replaceChildren(...prev.nodes);
    modalFn = prev.fn;
    sheet.querySelector('.formbody').scrollTop = prev.y;
    sheet.querySelector('header button')?.focus({ preventScroll: true });
    return true;
  }
  layers.length = 0;
  sheet.close();
  sheet.replaceChildren();
  modalFn = null;
  queueMicrotask(syncBack);
  return true;
}
function modal(title, body, footer = '', fn = null) {
  const nested = mobile.matches && sheet.open && !failed && !dirty;
  if (nested) {
    resetDrag();
    document.body.append($('#notice'));
    layers.push({
      nodes: [...sheet.childNodes],
      fn: modalFn,
      y: sheet.querySelector('.formbody').scrollTop,
    });
  } else dismiss(true);
  modalFn = fn;
  const back = nested ? btn('close', 'ChevronLeft', '返回上一步', 'ib sheetUp') : '';
  sheet.innerHTML =
    '<header>' +
    back +
    '<h2>' +
    esc(title) +
    '</h2>' +
    btn(nested ? 'dismissAll' : 'close', 'X', '关闭') +
    '</header><div class="formbody">' +
    body +
    '</div><div class="error" role="alert"></div>' +
    (footer ? '<footer>' + footer + '</footer>' : '');
  if (!sheet.open) sheet.showModal();
  else sheet.querySelector('header button')?.focus({ preventScroll: true });
  sheet.querySelector('.formbody').scrollTop = 0;
  syncBack();
}
sheet.oncancel = (e) => {
  e.preventDefault();
  if (!busy) dismiss();
};
const info = (s) => `<p class="hint">${esc(s)}</p>`;
const input = (id, title, value = '', placeholder = '', type = 'text', extra = '') =>
  `<label class="input"><span>${esc(title)}</span><div><input autocomplete="off" autocorrect="off" autocapitalize="off" type="${type}" id="${id}" value="${esc(value)}" placeholder="${esc(placeholder)}">${type === 'password' ? btn('see', 'Eye', '显示或隐藏', 'ib', id) : ''}${extra}</div></label>`;
const val = (k) => $('#' + k).value;
const select = (k, title, arr, v) =>
  `<label class="input"><span>${esc(title)}</span><div><select id="${k}">${arr.map(([id, t]) => `<option value="${esc(id)}" ${id == v ? 'selected' : ''}>${esc(t)}</option>`).join('')}</select></div></label>`;
async function request(path = 'vault', method = 'GET', body, headers = {}) {
  let res;
  try {
    res = await fetch('/api/' + path, {
      method,
      body,
      headers: { 'X-Mimaji': '1', ...headers },
      cache: 'no-store', redirect: 'error',
      signal: AbortSignal.timeout(18000),
    });
  } catch {
    throw Error('无法连接 NAS，请检查网络后重试');
  }
  if (!res.ok && res.status !== 304)
    throw Object.assign(
      Error(
        {
          401: '设备未连接或授权已过期',
          403: '连接被拒绝',
          412: '另一台设备已修改密码库',
          413: '密码库超过 16 MB',
          429: '尝试次数过多，请一分钟后重试',
          500: '无法读取或保存，请检查数据目录与备份',
        }[res.status] || '请求失败，请稍后重试',
      ),
      { status: res.status },
    );
  return res;
}
function gate(stage = 'connect', error = '') {
  const create = stage === 'create',
    connect = stage === 'connect',
    retry = stage === 'retry',
    blocked = stage === 'blocked';
  root.className = 'gate';
  root.innerHTML = `<main class="gatecard">${mark}<h1>密码集</h1><p>${blocked ? '请通过 HTTPS 访问你的私人密码库' : retry ? '暂时无法连接密码库' : connect ? '连接你的私人密码库' : create ? '为你的密码库设置主密码' : '输入主密码以解锁'}</p>
 ${blocked ? info('当前连接不支持安全加密。请在 NAS 上配置受信任的 HTTPS 反向代理。') : retry ? '' : input('master', connect ? '设备访问码' : '主密码', '', create ? '至少 12 个字符' : connect ? '数据目录中的 access.txt' : '输入主密码', 'password')}
 ${create ? input('repeat', '确认主密码', '', '再次输入主密码', 'password') + info('主密码只在本机使用，遗忘后无法找回。创建后可导入钥集旧版。') : ''}
 <div class="error">${esc(error)}</div>${blocked ? '' : action(retry ? 'retry' : 'submit', retry ? '重新连接' : connect ? '连接 NAS' : create ? '创建密码库' : '解锁', 'primary wide', retry ? 'RefreshCw' : connect ? 'ArrowRight' : 'LockKeyhole', stage)}
 ${(stage==='unlock'||stage==='offline')&&Device.enabled()?action('bio','面容或指纹解锁','secondary wide','LockKeyhole',stage):''}
 ${stage!=='offline'&&Device.read()?action('cacheGate','查看离线副本','quiet wide','CloudOff'):''}
 ${stage==='offline'?action('retry','重新连接','quiet wide'):''}
 ${recipient?'':action('demo', '浏览演示库', 'quiet wide', 'LayoutGrid')}<small>${esc(location.host)}</small>${action('changeServer','切换服务器','quiet wide')}</main>`;
  if (!mobile.matches && !Device.enabled()) $('#master')?.focus();
}
async function boot() {
  if (preview) return startDemo();
  if (!window.isSecureContext || !crypto.subtle) return gate('blocked');
  let token = epoch;
  try {
    const check=await fetch('/healthz',{redirect:'error',cache:'no-store',signal:AbortSignal.timeout(10000)}).catch(()=>null);
    if(!check?.ok || (await check.text()).trim()!=='ok')throw Error('无法访问密码集，请检查地址、网络和 HTTPS 证书。');
    if(epoch!==token)return;
    const r = await request();
    if (epoch === token) gate(r.status === 204 ? 'retry' : 'unlock',r.status===204?'此服务尚未创建密码库，请先在网页端创建。':'');
  } catch (e) {
    if (epoch === token) gate(e.status === 401 ? 'connect' : 'retry', e.status === 401 ? '' : e.message);
  }
}
async function submit(stage,quick=false) {
  const pass = val('master'),
    token = epoch;
    const event = { offline: '离线解锁', connect: '设备认证', create: '创建主密码', unlock: '解锁密码库' }[stage];
  if (stage === 'connect') {
    try {
      await request('connect', 'POST', pass.trim());
    } catch (e) {
      if (e.status === 401) throw Error('设备访问码不正确');
      throw e;
    }
      logEvent(event); return boot();
  }
  if (stage === 'create') {
    need(pass.length >= 12 && pass === val('repeat'), '主密码至少 12 个字符，两次输入须一致');
    let s = b64(random(16)),
      k = await derive(pass, s),
      d = normalize({ rows: [] });
    let r = await request('vault', 'PUT', JSON.stringify(await seal(d, k, s)), { 'If-None-Match': '*' });
      if (token === epoch) { logEvent(event); start(d, k, s, r.headers.get('ETag')); }
    return;
  }
  const cached=stage==='offline';
  let r = cached ? null : await request(),
    box = cached ? JSON.parse(Device.read()).box : await r.json(),
    k = quick ? await crypto.subtle.importKey('raw',bytes(await biometrics()),'AES-GCM',false,['encrypt','decrypt']) : await derive(pass, box.salt),
    d = normalize(await unseal(box, k));
  if (token === epoch) {
      logEvent(event);
    let pending = failed,
      held = draftBox;
    offline=cached;
    if(!cached){
      if(Device.enabled()&&!quick && Device.read() && JSON.parse(Device.read()).box.salt!==box.salt)Device.forget();
      rememberBox(box);
    }
    start(d, k, box.salt, cached?'':r.headers.get('ETag'));
    if(recipient){chooseCredential();return}
    if (pending) {
      failed = pending;
      sync = '未保存';
      statusBar();
      run('settings');
    } else if (held) {
      await resumeEditor(held, k, etag);
    }
  }
}
function startDemo() {
  start(demoData(), null, '', '', true);
}
function start(data, k, s, t, example = false) {
  epoch++;
  maskOverride=null;
  demo = example;
  db = data;
  key = k;
  salt = s;
  etag = t;
  last = now();
  mode = 'all';
  q = selected = '';
  opened = false;
  ordering = 'new';
  failed = null;
  sync = demo ? '演示模式' : offline ? '离线只读' : '已同步';
  draw();
}
function lock() {
  recent.clear();
  genState = null;
  resetPhone();
  clearTimeout(pressTimer);
  touch = null;
  const isDemo = demo;
  if (!demo && dirty && editorSource && $('#platform')) {
    try { holdEditor(); } catch { draftBox=null; }
  }
  epoch++;
  dismiss(true);
  db = key = null;
  opened = false;
  syncBack();
  salt = etag = q = selected = '';
  mode = 'all';
  demo = false;
  $('#notice').replaceChildren();
  root.replaceChildren();
  if (isDemo && preview) {
    root.className = 'gate';
    root.innerHTML = `<main class="gatecard">${mark}<h1>密码集</h1><p>演示已结束，未保存任何修改</p>${action('demo', '重新体验', 'primary wide')}</main>`;
  } else if (isDemo) boot();
  else if(offline){offline=false;if(Device.read())cacheGate();else boot()}else gate('unlock');
}
async function upload(box, expected) {
  return request('vault', 'PUT', JSON.stringify(box), { 'If-Match': expected });
}
async function commit(d, msg, after = () => {}, newKey = key, newSalt = salt) {
  if(offline||recipient)return toast('当前仅可查看，请连接 NAS 后编辑');
  let token = epoch,
    t = etag;
  if (!demo) {
    const box = await seal(d, newKey, newSalt);
    if (epoch !== token) return;
    try {
      const r = await upload(box, t);
      if (epoch !== token) return;
      etag = r.headers.get('ETag');
      if(newSalt!==salt)Device.forget();
      rememberBox(box);
      key = newKey;
      salt = newSalt;
      sync = '已同步';
    } catch (e) {
      if (epoch !== token) return;
      failed = box;
      sync = '未保存';
      statusBar();
      modal(
        '修改未写入 NAS',
        info(e.message) +
          info(
            '你的编辑没有覆盖服务器版本。请先下载本次修改的加密副本，再重新加载密码库。副本使用本次设置的主密码。',
          ) +
          action('rescue', '下载未保存的加密副本', 'secondary wide', 'Download'),
        action('reload', '重新加载', 'primary'),
      );
      return;
    }
  }
  if(msg==='设置已保存')maskOverride=null;
  db = d;
  failed = null;
  if (!demo && msg !== '设置已保存') logEvent(msg);
  dismiss(true);
  after();
  draw();
  syncBack();
  toast(demo ? '演示模式 · 仅本次有效' : msg);
}
async function refresh(manual = false) {
  if(offline||recipient)return;
  if (!db || demo || busy || sheet.open || selectedBatch || refreshing || failed) return;
  let token = epoch,
    prev = etag;
  refreshing = true;
  try {
    const r = await request('vault', 'GET', undefined, { 'If-None-Match': prev });
    if (token !== epoch || busy || selectedBatch || sheet.open || prev !== etag) return;
    if (r.status !== 304) {
      if (r.status === 204) {
        lock();
        return;
      }
      let box = await r.json();
      if (box.salt !== salt) {
        Device.forget();Device.clearCache();
        lock();
        return;
      }
      let data = normalize(await unseal(box, key));
      if (token !== epoch || busy || selectedBatch || sheet.open || prev !== etag) return;
      rememberBox(box);
      db = data;
      etag = r.headers.get('ETag');
      draw();
      toast('已同步其他设备的修改');
    } else if (manual) toast('已是最新版本');
    sync = '已同步';
  } catch (e) {
    if (epoch === token && prev === etag && !busy && !sheet.open && !failed) {
      sync = '连接中断';
      if (e.status === 401) {
        lock();
        gate('connect');
      } else if (manual) toast(e.message);
    }
  } finally {
    refreshing = false;
    statusBar();
  }
}
function statusBar() {
  const b = $('#sync');
  const pill = $('.profilehero [data-a=sync]');
  if (pill)
    pill.innerHTML =
      I(demo ? 'LayoutGrid' : sync === '已同步' ? 'CloudCheck' : 'CloudOff', 16) +
      '<span>' +
      sync +
      '</span>';
  if (b)
    b.innerHTML =
      I(demo ? 'LayoutGrid' : sync === '已同步' ? 'CloudCheck' : 'CloudOff', 17) +
      '<span>' +
      sync +
      '</span>';
}
function download(box, kind = '备份') {
  VaultExport.save(JSON.stringify(box));
}
