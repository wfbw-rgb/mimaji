let genState = null;

const savedMode = 't:生成的密码';
const savedRows = () => subset(savedMode).sort((a, b) => b.changed - a.changed);
function newRoll(n = 20, sym = true) {
  return { n, sym, value: generate(n, sym), name: '', saved: '' };
}
function generatorUI() {
  if (!genState) genState = newRoll();
  const g = genState;
  return `<section class="genbox">
 <div class="genresult"><div class="row"><span>随机密码</span>${btn('roll', 'RefreshCw', '重新生成', 'ib')}</div><div id="generated"></div>
 <div class="genacts">${action('copyGen', '复制密码', 'secondary', 'Copy') + action('use', '用于新账号', 'secondary', 'Plus')}</div></div>
 <div class="genoptions">
 <label class="row" for="len"><strong class="grow">密码长度</strong><span id="length"></span></label>
 <input id="len" type="range" min="12" max="64" value="${g.n}">
 <label class="check"><span class="grow">包含特殊符号</span><input id="symbols" type="checkbox" ${g.sym ? 'checked' : ''}></label>
 </div>
 <div class="saveline"><input id="genName" enterkeyhint="done" autocomplete="off" placeholder="记录名称（可选）" aria-label="记录名称" maxlength="80" value="${esc(g.name)}">${action('saveGen', '保存记录', 'primary', 'Archive')}</div>
 <p class="genhint">${demo ? '演示模式下，刷新后记录会清空。' : '只有点击保存，密码才会写入加密库。'}</p>
 </section>`;
}
function renderRoll() {
  const g = genState,
    el = $('#generated');
  if (!g || !el) return;
  el.innerHTML = isHidden() ? '••••••••••••' : Array.from(
    g.value,
    (c) => `<span class="${/\d/.test(c) ? 'num' : /[a-z]/i.test(c) ? '' : 'punct'}">${esc(c)}</span>`,
  ).join('');
  $('#length').textContent = g.n + ' 位';
  const b = $('[data-a=saveGen]');
  b.disabled = !!g.saved;
  b.innerHTML =
    I(g.saved ? 'Check' : 'Archive', 17) + '<span>' + (g.saved ? '已保存' : '保存记录') + '</span>';
  $('#genName').disabled = !!g.saved;
  $('#genName').oninput = () => (g.name = val('genName'));
  $('#len').oninput = $('#symbols').onchange = roll;
}
function roll() {
  const previous = genState;
  genState = newRoll(+val('len'), $('#symbols').checked);
  if (!previous?.saved) genState.name = previous?.name || '';
  $('#genName').value = genState.name;
  renderRoll();
}
function generator() {
  if (mobile.matches) return go('generator');
  if (!genState || genState.saved) genState = newRoll();
  modal(
    '密码生成器',
    generatorUI() + option('saved', '已保存的记录 · ' + savedRows().length, 'History'),
  );
  renderRoll();
}
function stampTime(t) {
  return new Date(t).toLocaleString('zh-CN', {
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
    hour12: false,
  });
}
async function saveGen() {
  let g = genState;
  if (!g || g.saved) return;
  let r = { ...empty(), kind: '生成的密码', changed: now(), pass: g.value };
  r.platform = g.name.trim() || '随机密码 · ' + stampTime(r.changed);
  const phone = mobile.matches && mode === 'generator';
  await commit({ ...db, rows: [r, ...db.rows] }, '已保存到生成记录', () => {
    g.saved = r.uid;
    g.name = r.platform;
    if (!phone) {
      mode = savedMode;
      q = '';
      selected = r.uid;
      opened = false;
    }
  });
}
function tabCode(m) {
  return m === 'otp'
    ? m
    : m === 'generator' || m === savedMode
      ? 'generator'
      : m === 'me'
        ? 'me'
        : 'home';
}
function tabs() {
  if (selectedBatch) return bulkBar();
  return (
    '<nav class="mob dock">' +
    [
      ['home', 'KeyRound', '密码'],
      ['otp', 'Timer', '验证码'],
      ['generator', 'Dices', '生成器'],
      ['me', 'UserRound', '我的'],
    ]
      .map(([m, i, t]) => {
        const active = tabCode(mode) === m;
        const element = btn('tab', i, t, active ? 'on' : '', m, t);
        return active ? element.replace('<button ', '<button aria-current="page" ') : element;
      })
      .join('') +
    '</nav>'
  );
}
function phoneRecord(d) {
  if (selectedBatch)
    return (
      '<button class="record batchRow" data-a="pickRow" data-v="' +
      d.uid +
      '"><i class="pickDot"></i>' +
      tile(d) +
      '<span class="grow"><strong class="clip">' +
      esc(label(d)) +
      '</strong><small class="clip">' +
      esc(isHidden() ? '••••••••' : sub(d)) +
      '</small></span></button>'
    );
  let isCode = mode === 'otp',
    star = d.fav ? '<i class="star">' + I('Star', 12) + '</i>' : '';
  let txt = d.kind === '生成的密码' ? stampTime(d.changed) + ' · ' + d.pass.length + ' 位' : sub(d);
  let right = d.trash
    ? ''
    : isCode
      ? btn('fastcode', 'Copy', '复制验证码', 'ib quick', d.uid)
      : d.pass
        ? btn('fastpass', 'Copy', '复制密码', 'ib quick', d.uid)
        : btn('quick', 'Ellipsis', '更多操作', 'ib quick', d.uid);
  let actions = d.trash
    ? ''
    : `<div class="swipeActions" inert>${btn('rowstar', 'Star', d.fav ? '取消收藏' : '收藏', '', d.uid, d.fav ? '取消' : '收藏') + btn('rowedit', 'Pencil', '编辑', '', d.uid, '编辑') + btn('rowtrash', 'Trash2', '回收站', '', d.uid, '删除')}</div>`;
  return `<div class="swipeRow">${actions}<div class="swipeFace">
 <button class="record ${selected === d.uid ? 'selected' : ''}" data-a="item" data-v="${d.uid}">${tile(d)}<span class="grow"><span class="rname"><strong class="clip">${esc(label(d))}</strong>${star}</span><small class="clip">${esc(isHidden() ? '••••••••' : txt)}</small></span>
 ${isCode ? '<span class="otp inlinecode"><b ' + (isHidden() ? '' : 'data-code="' + d.uid + '"') + '>' + (isHidden() ? '••• •••' : '—') + '</b><i class="ring"></i></span>' : ''}</button>
 ${right}</div></div>`;
}
function phoneRows(list) {
  return '<div class="phoneRows">' + list.map(phoneRecord).join('') + '</div>';
}
function specialPhone() {
  if (mode === 'me') return mePage();
  let list = savedRows();
  return (
    generatorUI() +
    `<div class="row savedtitle"><h3 class="grow">最近保存</h3>${action('saved', '全部 ' + list.length, 'quiet', 'ChevronRight')}</div>` +
    (list.length ? phoneRows(list.slice(0, 5)) : '<p class="nosaved">还没有保存的密码</p>')
  );
}
async function rowAction(a, id) {
  let r = db.rows.find((x) => x.uid === id);
  if (!r) return;
  if (a === 'fastpass' || a === 'fastuser')
    return copy(a === 'fastpass' ? r.pass : r.user, epoch, r, a === 'fastpass' ? '密码' : '账号');
  if (a === 'fastcode') {
    let token = epoch;
    return copy(await otp(r.totp), token, r, '验证码');
  }
  resetSwipe();
  if (a === 'restoreRow')
    return commit(
      { ...db, rows: db.rows.map((x) => (x === r ? { ...x, trash: 0 } : x)) },
      '已恢复到密码库',
    );
  if (a === 'quick') {
    return modal(
      label(r),
      (r.user ? option('fastuser', '复制账号', 'UserRound', id) : '') +
        (r.pass ? option('fastpass', '复制密码', 'Copy', id) : '') +
        (r.totp ? option('fastcode', '复制验证码', 'Timer', id) : '') +
        option('rowstar', r.fav ? '取消收藏' : '加入收藏', 'Star', id) +
        option('rowedit', '编辑', 'Pencil', id) +
        option('rowtrash', '移至回收站', 'Trash2', id, 'danger'),
    );
  }
  if (a === 'rowedit') return edit(r);
  if (a === 'rowstar')
    return commit(
      { ...db, rows: db.rows.map((x) => (x === r ? { ...x, fav: !x.fav } : x)) },
      r.fav ? '已取消收藏' : '已收藏',
    );
  if (a === 'rowtrash')
    return modal(
      '移至回收站？',
      info(label(r) + ' 可在回收站恢复。'),
      action('close', '取消', 'secondary') + action('ok', '移至回收站', 'primary red'),
      () =>
        commit(
          { ...db, rows: db.rows.map((x) => (x === r ? { ...x, trash: now() } : x)) },
          '已移至回收站',
        ),
    );
}
mobile.addEventListener('change', () => {
  if (!db) return;
  selectedBatch = null;
  if (!mobile.matches) activePanel = '';
  if (mobile.matches && ['trash', 'risk'].includes(mode)) {
    activePanel = mode;
    mode = 'me';
    q = '';
    opened = false;
  }
  if (mobile.matches && mode.startsWith('t:') && mode !== savedMode) {
    kindFilter = mode.slice(2);
    mode = 'all';
  }
  if (!mobile.matches && ['me', 'generator'].includes(mode)) {
    mode = 'all';
    opened = false;
  }
  draw();
  syncBack();
});
let handledPress = false;
let touch = null,
  pressTimer,
  ignoreUntil = 0;
function resetSwipe(except) {
  for (let row of $$('.swipeRow.slid'))
    if (row !== except) {
      row.classList.remove('slid');
      row.querySelector('.swipeActions').inert = true;
    }
}
root.addEventListener(
  'touchstart',
  (e) => {
    handledPress = false;
    clearTimeout(pressTimer);
    touch = null;
    if (!mobile.matches || !db || busy || selectedBatch || e.touches.length !== 1 || sheet.open) return;
    let row = e.target.closest('.swipeRow');
    resetSwipe(row);
    let t = e.touches[0],
      record = e.target.closest('.record');
    if (!record || !row?.querySelector('.swipeActions')) return;
    touch = { x: t.clientX, y: t.clientY, row, dx: 0 };
    pressTimer = setTimeout(() => {
      if (!touch || !row.isConnected || busy || !db || sheet.open || failed) return;
      handledPress = true;
      ignoreUntil = now() + 450;
      touch = null;
      rowAction('quick', record.dataset.v);
    }, 500);
  },
  { passive: true },
);
root.addEventListener(
  'touchmove',
  (e) => {
    if (!touch) return;
    const t = e.touches[0],
      dx = t.clientX - touch.x,
      dy = t.clientY - touch.y;
    if (Math.abs(dx) + Math.abs(dy) < 9) return;
    clearTimeout(pressTimer);
    if (Math.abs(dy) > Math.abs(dx)) {
      touch = null;
      return;
    }
    touch.dx = dx;
  },
  { passive: true },
);
root.addEventListener('touchend', (e) => {
  if (handledPress) {
    handledPress = false;
    if (e.cancelable) e.preventDefault();
    ignoreUntil = now() + 300;
    return;
  }
  clearTimeout(pressTimer);
  if (!touch) return;
  const { row, dx } = touch;
  touch = null;
  if (Math.abs(dx) > 34) {
    row.classList.toggle('slid', dx < 0);
    row.querySelector('.swipeActions').inert = dx >= 0;
    ignoreUntil = now() + 330;
  }
});
root.addEventListener('touchcancel', () => {
  touch = null;
  clearTimeout(pressTimer);
});
root.addEventListener('contextmenu', (e) => {
  if (mobile.matches && e.target.closest('.record')) e.preventDefault();
});
root.addEventListener(
  'click',
  (e) => {
    if (!mobile.matches) return;
    if (now() < ignoreUntil && e.target.closest('.swipeFace')) {
      e.stopPropagation();
      return;
    }
    if (e.target.closest('.slid .swipeFace')) {
      resetSwipe();
      e.stopPropagation();
    }
  },
  true,
);
let dragSheet;
sheet.addEventListener(
  'touchstart',
  (e) => {
    dragSheet =
      mobile.matches && !busy && e.target.closest('header') && !e.target.closest('button')
        ? e.touches[0].clientY
        : null;
  },
  { passive: true },
);
sheet.addEventListener(
  'touchmove',
  (e) => {
    if (dragSheet == null || !sheet.open) return;
    sheet.style.transform = 'translateY(' + Math.max(0, e.touches[0].clientY - dragSheet) + 'px)';
  },
  { passive: true },
);
function resetDrag() {
  dragSheet = null;
  sheet.style.removeProperty('transform');
}
sheet.addEventListener('touchend', (e) => {
  const close = dragSheet != null && e.changedTouches[0].clientY - dragSheet > 86;
  resetDrag();
  if (close && !busy && sheet.open) dismiss();
});
sheet.addEventListener('touchcancel', resetDrag);
sheet.addEventListener('click', (e) => {
  if (busy || now() < ignoreUntil || e.target !== sheet) return;
  const r = sheet.getBoundingClientRect();
  if (e.clientY < r.top || e.clientY > r.bottom || e.clientX < r.left || e.clientX > r.right) dismiss();
});
