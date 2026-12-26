'use strict';
// Tab and sheet state stays in memory. History entries never contain vault data.
const phoneViews = new Map();
let activePanel = '',
  kindFilter = '',
  detailY = 0,
  selectedBatch = null;
let backPending = false;
const layers = [];
function resetPhone() {
  phoneViews.clear();
  layers.length = 0;
  activePanel = kindFilter = '';
  selectedBatch = null;
  detailY = 0;
}
function syncBack() {
  if (backPending) return;
  const layered =
    mobile.matches &&
    db &&
    (sheet.open || opened || selectedBatch || mode === savedMode || (mode === 'me' && activePanel));
  try {
    if (layered && !history.state?.mmjOverlay) history.pushState({ mmjOverlay: true }, '');
    else if (!layered && history.state?.mmjOverlay) {
      backPending = true;
      history.back();
    }
  } catch {
    backPending = false;
  }
}
function navigateBack() {
  if (!db || !mobile.matches || busy) return;
  if (sheet.open) return dismiss();
  if (opened) return phoneBack();
  if (selectedBatch) return toggleSelect();
  if (mode === savedMode) return changeTab('generator');
  if (mode === 'me' && activePanel) return expandPanel(activePanel);
}
addEventListener('popstate', () => {
  const internal = backPending;
  backPending = false;
  if (!internal && !history.state?.mmjOverlay) navigateBack();
  syncBack();
});
function phoneBack() {
  opened = false;
  root.classList.remove('opened');
  if (mobile.matches) {
    $('#records').scrollTop = detailY;
    $('#detail').replaceChildren();
  } else detail();
  syncBack();
}
function mobileSnapshot() {
  const key = tabCode(mode);
  if (mode === savedMode) return;
  phoneViews.set(key, {
    mode,
    q,
    y: opened ? detailY : $('#records')?.scrollTop || 0,
    ordering,
    x: $('.chips')?.scrollLeft || 0,
  });
}
function changeTab(to) {
  if (tabCode(mode) === to && mode !== savedMode) {
    if (to === 'me' && activePanel) expandPanel(activePanel);
    $('#records').scrollTo({ top: 0, behavior: 'smooth' });
    return;
  }
  mobileSnapshot();
  selectedBatch = null;
  const view = phoneViews.get(to) || { mode: to === 'home' ? 'all' : to };
  mode = view.mode;
  q = view.q || '';
  ordering = view.ordering || 'new';
  selected = '';
  opened = false;
  draw();
  $('#records').scrollTop = view.y || 0;
  if ($('.chips')) $('.chips').scrollLeft = view.x || 0;
  syncBack();
}
function showSaved() {
  if (mobile.matches) {
    mobileSnapshot();
    ordering = 'new';
  }
  go(savedMode);
  syncBack();
}
function openFilters() {
  const kinds = types.filter((k) => k === kindFilter || db.rows.some((x) => !x.trash && x.kind === k));
  const choices = [
    ['new', '最近更新'],
    ['recent', '最近复制（本次解锁）'],
    ['az', '按名称'],
    ['group', '按分组'],
  ];
  const content =
    select('sortChoice', '排序方式', choices, ordering) +
    select('kindChoice', '资料类型', [['', '全部类型'], ...kinds.map((k) => [k, k])], kindFilter);
  modal('筛选与排序', content, action('resetView', '重置', 'secondary') + action('ok', '完成'), () => {
    ordering = val('sortChoice');
    kindFilter = val('kindChoice');
    dismiss(true);
    draw();
    $('#records').scrollTop = 0;
  });
}
function toggleSelect() {
  const y = $('#records').scrollTop;
  if (!selectedBatch && !$('.record')) return toast('当前列表没有可选择的记录');
  selectedBatch = selectedBatch ? null : new Set();
  draw();
  $('#records').scrollTop = y;
  syncBack();
}
function updateBulk() {
  const all = $$('#records .record');
  for (const el of all) {
    const on = selectedBatch.has(el.dataset.v);
    el.classList.toggle('picked', on);
    el.setAttribute('aria-pressed', String(on));
    el.querySelector('.pickDot').innerHTML = on ? I('Check', 16) : '';
  }
  $('#pickCount').textContent = '已选 ' + selectedBatch.size + ' 项';
  $('#pickAll').textContent = selectedBatch.size === all.length ? '取消全选' : '全选';
  $$('.bulkbar button').forEach((b) => (b.disabled = !selectedBatch.size));
}
function bulkBar() {
  return (
    '<nav class="mob dock bulkbar">' +
    action('batchGroup', '分组', '', 'Folder') +
    action('batchFav', '收藏', '', 'Star') +
    action('batchTrash', '回收站', 'danger', 'Trash2') +
    '</nav>'
  );
}
function panelContent(id, items) {
  if (!items.length)
    return `<div class="noissues">${I(id === 'risk' ? 'ShieldCheck' : 'Trash2', 19)}${id === 'risk' ? '暂无需要检查的记录' : '回收站是空的'}</div>`;
  const dup = new Map();
  if (id === 'risk')
    for (const row of items) if (row.pass) dup.set(row.pass, (dup.get(row.pass) || 0) + 1);
  return items
    .map((d) => {
      const tags = issues(d, []);
      if (dup.get(d.pass) > 1) tags.unshift('密码重复');
      const why = id === 'risk' ? tags.join(' · ') : date(d.trash) + ' 删除';
      return `<div class="panelLine"><button class="panelDetail" data-a="item" data-v="${d.uid}">${tile(d)}<span class="grow"><strong class="clip">${esc(label(d))}</strong><small class="clip">${esc(why)}</small></span></button>
   ${id === 'risk' ? btn('rowedit', 'Pencil', '编辑' + label(d), 'ib', d.uid) : action('restoreRow', '恢复', 'quiet', '', d.uid)}</div>`;
    })
    .join('');
}
function toolPanel(id, title, icon) {
  const items = subset(id).sort((a, b) => (id === 'trash' ? b.trash - a.trash : b.changed - a.changed));
  const on = activePanel === id;
  const clear = id === 'trash' && items.length
    ? '<div class="trashActions">' + action('clearTrash', '清空回收站', 'quiet danger', 'Trash2') + '</div>'
    : '';
  return `<section class="fold ${id}"><button class="profileLine" data-a="expand" data-v="${id}" aria-expanded="${on}" aria-controls="panel-${id}"><i>${I(icon, 19)}</i><span class="grow">${title}</span>
 <small class="${id === 'risk' && items.length ? 'caution' : ''}">${items.length ? items.length + (id === 'risk' ? ' 项待检查' : ' 条') : id === 'risk' ? '暂无异常' : '空'}</small>${I('ChevronDown', 17)}</button>
 <div id="panel-${id}" class="panelResults" ${on ? '' : 'hidden'}>${on ? clear + panelContent(id, items) : ''}</div></section>`;
}
function expandPanel(id) {
  const row = $('[data-a=expand][data-v="' + id + '"]');
  const oldY = row?.getBoundingClientRect().top || 0;
  activePanel = activePanel === id ? '' : id;
  const area = $('#records'),
    y = area.scrollTop;
  area.innerHTML = mePage();
  const newRow = $('[data-a=expand][data-v="' + id + '"]');
  area.scrollTop = y;
  const target = Math.max(
    area.getBoundingClientRect().top,
    Math.min(oldY, area.getBoundingClientRect().bottom - 215),
  );
  if (activePanel) area.scrollTop += newRow.getBoundingClientRect().top - target;
  else if (newRow.getBoundingClientRect().top < area.getBoundingClientRect().top) area.scrollTop = 0;
  newRow.focus({ preventScroll: true });
  syncBack();
}
function profileLink(a, title, i, meta) {
  return `<button class="profileLine ${a}" data-a="${a}"><i>${I(i, 18)}</i><span class="grow">${title}</span><small>${esc(meta)}</small>${I('ChevronRight', 16)}</button>`;
}
function mePage() {
  const icon = demo ? 'LayoutGrid' : sync === '已同步' ? 'CloudCheck' : 'CloudOff';
  return `<div class="profilehero">${mark}<div class="grow"><strong>个人密码库</strong><small>${subset('all').length} 条记录</small></div>${btn('sync', icon, sync, 'pill', '', sync)}</div>
 <h4>安全与恢复</h4><div class="menucard">${toolPanel('risk', '安全检查', 'ShieldCheck') + toolPanel('trash', '回收站', 'Trash2')}</div>
 <h4>数据与偏好</h4><div class="menucard">${profileLink('backup', '导入与备份', 'Archive', '') + profileLink('settings', '设置', 'Settings', db.timeout + ' 分钟自动锁定')}</div>
 ${action('lock', demo ? '退出演示' : '立即锁定', 'secondary wide locknow', demo ? 'LogOut' : 'LockKeyhole')}
 <div class="edition">密码集 Android 1.0.2 · 个人版</div>`;
}
function mobileHead() {
  const gen = mode === 'generator',
    me = mode === 'me',
    home = tabCode(mode) === 'home',
    saved = mode === savedMode;
  const title = me ? '我的' : gen ? '密码生成器' : saved ? '生成记录' : home ? '密码集' : '验证码';
  const chips = [['all', '全部'], ['fav', '收藏'], ...groupNames().map((g) => ['g:' + g, g])];
  if (selectedBatch)
    return `<div class="listhead phoneHead"><div class="row multiHeader"><button type="button" class="quiet" id="pickAll" data-a="toggleAll">全选</button><strong id="pickCount"></strong>${action('selectRows', '完成', 'quiet')}</div></div>`;
  const tools = home
    ? action('selectRows', '选择', 'quiet startPick') +
      btn(
        'filters',
        'SlidersHorizontal',
        '筛选与排序',
        'ib sort' + (kindFilter || ordering !== 'new' ? ' filtered' : ''),
      ) +
      privacyButton() +
      btn('add', 'Plus', '新增密码', 'plus ib')
    : mode === 'otp'
      ? btn('sort', 'ArrowDownUp', '排序', 'ib sort') + privacyButton() + btn('add', 'Plus', '新增密码', 'plus ib')
      : saved
        ? btn('sort', 'ArrowDownUp', '排序', 'ib sort') + privacyButton()
        : privacyButton();
  return `<div class="listhead phoneHead"><div class="row spaced">${saved ? btn('tab', 'ChevronLeft', '返回生成器', 'ib', 'generator') : ''}<h1 class="clip">${esc(title)}</h1><div class="grow"></div>${tools}</div>
 ${me || gen ? '' : `<div class="search">${I('Search', 18)}<input type="search" id="query" autocomplete="off" autocapitalize="off" placeholder="${mode === 'otp' ? '搜索验证码' : saved ? '搜索生成记录' : '搜索账号、名称或网站'}" aria-label="搜索" value="${esc(q)}"></div>`}
 ${home ? '<div class="chips">' + (kindFilter ? action('clearKind', kindFilter, 'kindChip', 'X') : '') + chips.map(([m, t]) => action('mode', t, m === mode ? 'current' : '', m === 'fav' ? 'Star' : '', m)).join('') + '</div>' : ''}
 </div>`;
}
function mobileEmpty() {
  let body = '',
    title = '';
  if (q) {
    title = '没有匹配的账号';
    body = action('clear', '清空搜索', 'quiet');
  } else if (tabCode(mode) === 'home' && kindFilter) {
    title = '当前类型下没有记录';
    body = action('clearKind', '清除类型筛选', 'quiet');
  } else if (mode === 'all') {
    title = '开始使用密码集';
    body =
      action('add', '添加第一条密码', 'primary', 'Plus') +
      info('如需迁移已有账号，请前往「我的」中的「导入与备份」。');
  } else if (mode === savedMode) {
    title = '还没有保存的密码';
    body = action('tab', '返回生成器', 'quiet', '', 'generator');
  } else if (mode === 'otp') {
    title = '还没有动态验证码';
    body = info('编辑密码时，填写动态验证码密钥。');
  } else {
    title = mode === 'fav' ? '还没有收藏' : '当前分组暂无记录';
    body = action('mode', '查看全部', 'quiet', '', 'all');
  }
  return (
    '<div class="empty">' + I(q ? 'SearchX' : 'Inbox', 36) + '<h3>' + title + '</h3>' + body + '</div>'
  );
}
