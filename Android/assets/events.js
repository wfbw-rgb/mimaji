let customIndex = 0,
  editorSource = null,
  draftBox = null;
function custom(f = { name: '', value: '', secret: true }) {
  let n = ++customIndex;
  return `<div class="custom"><div class="row">${input('fn' + n, '字段名称', f.name)}${btn('remove', 'Trash2', '移除字段', 'ib danger')}</div><label class="input"><span>内容</span><textarea class="${f.secret ? 'obscured' : ''}" rows="2" spellcheck="false">${esc(f.value)}</textarea></label><label class="check"><input type="checkbox" ${f.secret ? 'checked' : ''}>遮挡此字段</label></div>`;
}
function edit(d = empty(), isNew = false) {
  if (mobile.matches && isNew && tabCode(mode) === 'home' && kindFilter && !d.platform)
    d.kind = kindFilter;
  if (isNew && mode.startsWith('g:')) d.group = mode.slice(2);
  const groupChoices = [
    ['', '不分组'],
    ...Array.from(new Set([...groupNames(),d.group].filter(Boolean))).map((v) => ['group:' + v, v]),
    ['__new_group__', '＋ 新建分组…'],
  ];
  modal(
    isNew ? '新增密码' : '编辑密码',
    brandEditor(d) +
      input('platform', '名称', d.platform, '例如 Apple、家庭 NAS') +
      input('user', '账号', d.user, '邮箱、手机号或用户名') +
      input(
        'pass',
        '密码',
        d.pass,
        '输入或生成密码',
        'password',
        btn('make', 'WandSparkles', '生成新密码'),
      ) +
      input('link', '网站', d.link, 'https://') +
      '<div class="grid">' +
      select('groupChoice', '分组', groupChoices, d.group ? 'group:' + d.group : '') +
      select(
        'kind',
        '资料类型',
        types.map((t) => [t, t]),
        d.kind,
      ) +
      '</div>' +
      '<div id="newGroupWrap" class="newGroupWrap" hidden>' +
      input('newGroup', '新分组名称', '', '例如 家庭、工作') +
      '</div>' +
      input('totp', '动态验证码密钥', d.totp, 'Base32 或 otpauth://', 'password') +
      `<label class="input"><span>备注</span><textarea id="note" rows="3" placeholder="添加备注">${esc(d.note)}</textarea></label>` +
      '<details ' +
      (d.fields.length || d.name || d.tags || d.expires || d.state ? 'open' : '') +
      '><summary>更多信息与自定义字段</summary>' +
      input('name', '别名或编号', d.name) +
      input('tags', '标签', d.tags, '多个标签以逗号分隔') +
      '<div class="grid">' +
      input('expires', '到期日期', d.expires, '', 'date') +
      select(
        'state',
        '状态',
        [
          ['', '未标记'],
          ['active', '可用'],
          ['used', '已用'],
          ['off', '停用'],
        ],
        d.state,
      ) +
      '</div>' +
      '<div id="customs">' +
      d.fields.map(custom).join('') +
      '</div>' +
      action('addField', '自定义字段', 'quiet', 'Plus') +
      '</details>' +
      (d.legacyRaw || d.refs.length ? '<label class="check danger"><input type="checkbox" id="removeLegacy">保存时移除此条原始说明与关联信息</label>' : ''),
    action('close', '取消', 'secondary') + action('ok', '保存'),
    async () => {
      let r = { ...d, changed: now() };
      for (let k of [
        'platform',
        'user',
        'link',
        'kind',
        'totp',
        'name',
        'tags',
        'expires',
        'state',
      ])
        r[k] = val(k).trim();
      const groupChoice = val('groupChoice');
      r.group =
        groupChoice === '__new_group__'
          ? val('newGroup').trim()
          : groupChoice.startsWith('group:')
            ? groupChoice.slice(6)
            : '';
      if (groupChoice === '__new_group__') need(r.group, '请输入新分组名称');
      r.icon = val('brandId');
      r.note = val('note');
      r.pass = val('pass');
      if ($('#removeLegacy')?.checked){r.refs=[];r.legacyRaw=''}
      need(r.platform, '请填写名称');
      if (r.link && r.link !== d.link) {
        const url = websiteUrl(r.link);
        need(url, '请输入网址或 IP:端口，地址中不能包含账号密码');
        r.link = url;
      }
      if (r.totp && r.totp !== d.totp)
        try {
          otpConfig(r.totp);
        } catch {
          throw Error('动态验证码密钥格式不正确');
        }
      r.fields = $$('.custom')
        .map((n) => ({
          name: n.querySelector('input').value.trim(),
          value: n.querySelector('textarea').value,
          secret: n.querySelector('[type=checkbox]').checked,
        }))
        .filter((f) => f.name || f.value);
      need(
        r.fields.every((f) => f.name && f.value),
        '请补全自定义字段或移除空项',
      );
      if (d.pass && d.pass !== r.pass)
        r.history = [{ name: date(now()) + ' 替换', value: d.pass, secret: true }, ...d.history].slice(
          0,
          5,
        );
      if (
        r.user &&
        (isNew || r.user !== d.user || r.platform !== d.platform) &&
        db.rows.some(
          (x) => !x.trash && x.uid !== r.uid && x.platform === r.platform && x.user === r.user,
        ) &&
        !confirm('已有相同账号，仍要保存吗？')
      )
        return;
      await commit(
        { ...db, rows: isNew ? [r, ...db.rows] : db.rows.map((x) => (x.uid === r.uid ? r : x)) },
        '已保存',
        () => {
          if (mobile.matches) {
            if (opened || isNew) selected = r.uid;
            if (isNew && !opened && mode === 'all' && !kindFilter && !q) {
              detailY = $('#records').scrollTop;
              opened = true;
            }
            return;
          }
          if (!subset(mode).some((x) => x.uid === r.uid)) mode = 'all';
          q = '';
          selected = r.uid;
          opened = true;
        },
      );
      if (!mobile.matches) $('.selected')?.scrollIntoView({ block: 'nearest' });
    },
  );
  editorSource = { d, isNew };
  chooseBrand();
  $('#newGroupWrap').hidden = $('#groupChoice').value !== '__new_group__';
  sheet.querySelector('.formbody').oninput = () => (dirty = true);
  sheet.querySelector('.formbody').onchange = (e) => {
    if (e.target.id === 'groupChoice') {
      const creating = e.target.value === '__new_group__';
      $('#newGroupWrap').hidden = !creating;
      dirty = true;
      if (creating) $('#newGroup').focus();
    }
    if (e.target.id === 'newGroup') dirty = true;
    if (e.target.type === 'checkbox')
      e.target
        .closest('.custom')
        ?.querySelector('textarea')
        .classList.toggle('obscured', e.target.checked);
  };
}
async function copy(text, token = epoch, record = null, what = '') {
  if (token !== epoch || !db) return;
  try {
    if(!prompt('copy',text)) throw Error();
    if (token === epoch) {

      if (record) recent.set(record.uid, now());
      toast(what ? what + '已复制' : '已复制到剪贴板');
    }
  } catch {
    if (token === epoch) toast('浏览器未允许复制，请检查剪贴板权限');
  }
}
async function run(a, v, b) {
  let d = cur(),
    token = epoch;
  if (a === 'close') return dismiss();
  if (a === 'dismissAll') {
    if (dirty && !confirm('放弃尚未保存的编辑？')) return;
    return dismiss(true);
  }
  if (a === 'cacheGate') return cacheGate();
  if (a === 'bio') return submit(v,true);
  if (a === 'fillAccount' && recipient && db && !demo){
    const item=db.rows.find(r=>r.uid===v&&!r.trash);
    if(item?.pass)prompt('fill',JSON.stringify({user:item.user,pass:item.pass}));
    return;
  }
  if (a === 'changeServer') return changeServer();
  if (a === 'submit') return submit(v);
  if (a === 'retry') return boot();
  if (a === 'demo') {
    if (failed || draftBox) return toast('请先解锁并处理上次修改');
    return startDemo();
  }
  if (a === 'see') {
    let x = $('#' + v);
    x.type = x.type === 'password' ? 'text' : 'password';
    b.innerHTML = I(x.type === 'password' ? 'Eye' : 'EyeOff');
    if (x.type === 'text')
      setTimeout(() => {
        if (x.isConnected) {
          x.type = 'password';
          b.innerHTML = I('Eye');
        }
      }, 15000);
    return;
  }
  if (!db) return;
  if (offline && ['add','edit','more','use','saveGen','rowedit','rowtrash','rowstar','fav','batch','selectRows','erase','restore','restoreRow','clearTrash','csv','import','clearLegacyInfo','change','logout'].includes(a))
    return toast('离线副本只读，请点击同步重新连接');
  if (offline && a==='togglePrivacy'){
    db.privacy=!db.privacy;dismiss(true);draw();return;
  }
  if (failed && !['reload', 'rescue', 'lock', 'sync'].includes(a)) {
    return modal(
      '仍有未保存的修改',
      info('先下载未保存的副本，再重新加载。') +
        action('rescue', '下载未保存的加密副本', 'secondary wide', 'Download'),
      action('reload', '重新加载', 'primary'),
    );
  }
  const patch = (p, msg, after) =>
    commit({ ...db, rows: db.rows.map((x) => (x.uid === selected ? { ...x, ...p } : x)) }, msg, after);
  switch (a) {
    case 'quickUnlock': return setupQuick();
    case 'provider': if(!prompt('provider',''))toast('请在系统设置中搜索自动填充，选择密码集');return;
    case 'dropCache':
      if(confirm('删除本机缓存？下次在线解锁会重新生成。')){Device.clearCache();toast('已清除离线副本')}
      return;
    case 'showEventLog': return showEventLog();
    case 'clearLog': eventLog = []; localStorage.removeItem('mimaji-event-log'); dismiss(); return toast('日志已清空');
    case 'clearLegacyInfo': {
      const count = legacyInfoCount();
      if (!count) return toast('当前密码库没有旧版原始说明或关联信息');
      return modal(
        '清除原始说明与关联信息',
        info(`将从 ${count} 条记录中删除旧版原始说明和关联信息。`) +
          info('账号、密码、备注、自定义字段、分组和密码历史都会保留。此操作无法撤销，请先确认。'),
        action('close', '取消', 'secondary') +
          action('confirmClearLegacyInfo', '确认清除', 'primary red', 'Trash2'),
      );
    }
    case 'confirmClearLegacyInfo': {
      const count = legacyInfoCount();
      if (!count) return dismiss();
      const rows = db.rows.map((r) => {
        const clean = { ...r, refs: [] };
        delete clean.legacyRaw;
        return clean;
      });
      return commit(
        { ...db, rows },
        `已清除 ${count} 条记录的原始说明与关联信息`,
      );
    }
    case 'tab':
      return changeTab(v);
    case 'saved':
      return showSaved();
    case 'expand':
      return expandPanel(v);
    case 'restoreRow':
      return rowAction(a, v);
    case 'filters':
      return openFilters();
    case 'resetView':
      $('#sortChoice').value = 'new';
      $('#kindChoice').value = '';
      return;
    case 'clearKind':
      kindFilter = '';
      return draw();
    case 'selectRows':
      return toggleSelect();
    case 'pickRow':
      if (selectedBatch.has(v)) selectedBatch.delete(v);
      else selectedBatch.add(v);
      return updateBulk();
    case 'toggleAll': {
      const els = $$('#records .record');
      selectedBatch =
        selectedBatch.size === els.length ? new Set() : new Set(els.map((n) => n.dataset.v));
      return updateBulk();
    }
    case 'saveGen':
      return saveGen();
    case 'fastpass':
    case 'fastuser':
    case 'fastcode':
    case 'quick':
    case 'rowedit':
    case 'rowtrash':
    case 'rowstar':
      return rowAction(a, v);
    case 'ok':
      return modalFn?.();
    case 'lock':
      return lock();
    case 'logout':
      await request('logout', 'POST');
      Device.forget();Device.clearCache();
      lock();
      return gate();
    case 'reload':
      if (confirm('确定已下载需要保留的内容？重新加载将舍弃未保存的修改。')) location.reload();
      return;
    case 'rescue':
      download(failed, '未同步副本');
      return;
    case 'sync':
      if(offline){lock();return boot()}
      if (failed) return run('settings');
      if (demo) return toast('演示库使用虚构数据，不会保存');
      return refresh(true);
    case 'menu':
      return modal(
        '密码集',
        menu() +
          option('syncNow', demo ? '演示模式' : sync, 'CloudCheck') +
          option('settings', '设置', 'Settings') +
          option('lock', demo ? '退出演示' : '立即锁定', 'LockKeyhole'),
      );
    case 'syncNow':
      dismiss(true);
      return run('sync');
    case 'settings':
      return settings();
    case 'backup':
      return backups();
    case 'batch':
      return batchDialog();
    case 'pickall': {
      let nodes = $$('[data-batch]'),
        checked = nodes.some((x) => !x.checked);
      nodes.forEach((n) => (n.checked = checked));
      return;
    }
    case 'batchGroup':
    case 'batchTrash':
    case 'batchRestore':
    case 'batchFav':
      return doBatch(a);
    case 'csv':
      if (demo) return toast('请在 NAS 连接后导入');
      return importCSV();
    case 'import':
      if (demo) return toast('请在 NAS 连接后导入');
      return importFile();
    case 'export':
      if (demo) return toast('演示库不保存数据');
      {
        let box = await seal(db, key, salt);
        if (token === epoch) download(box);
        return;
      }
    case 'change':
      return modal(
        '更换主密码',
        input('current', '当前主密码', '', '', 'password') +
          input('newpw', '新主密码', '', '至少 12 个字符', 'password') +
          input('again', '确认新主密码', '', '', 'password') +
          info('新密码仅用于新版本。旧的加密备份仍使用原密码，其他页面需要重新解锁。'),
        action('ok', '确认更换'),
        async () => {
          const old = val('current'),
            p = val('newpw'),
            k = key,
            s = salt,
            data = db;
          need(p === val('again') && p.length >= 12, '请输入两次相同的新主密码，至少 12 个字符');
          await unseal(await seal(data, k, s), await derive(old, s));
          let ns = b64(random(16)),
            nk = await derive(p, ns);
          if (token === epoch) await commit(data, '主密码已更换', () => {}, nk, ns);
        },
      );
    case 'mode':
      return go(v);
    case 'togglePrivacy':
      if (demo) {
        db = { ...db, privacy: !db.privacy };
        dismiss(true);
        draw();
        return toast(db.privacy ? '已隐藏详情字段' : '已显示详情字段');
      }
      return commit({ ...db, privacy: !db.privacy }, db.privacy ? '已显示详情字段' : '已隐藏详情字段', () => { dismiss(true); });
    case 'types':
      return modal(
        '资料类型',
        types
          .filter((t) => subset('t:' + t).length)
          .map((t, j) => nav('t:' + t, 'Folder', t, groupColors[j % 5], subset('t:' + t).length))
          .join('') || info('尚未添加任何资料'),
      );
    case 'clear':
      q = '';
      return draw();
    case 'item':
      return openItem(v);
    case 'back':
      return phoneBack();
    case 'sort':
      return modal(
        '排序方式',
        [
          ['new', '最近更新'],
          ['recent', '最近复制（本次解锁）'],
          ['az', '按名称'],
          ['group', '按分组'],
        ]
          .map(([id, t]) => option('order', t, id === ordering ? 'Check' : 'ArrowDownUp', id))
          .join(''),
      );
    case 'order':
      ordering = v;
      dismiss();
      drawList();
      $('#records').scrollTop = 0;
      return;
    case 'fav':
      return patch({ fav: !d.fav }, d.fav ? '已取消收藏' : '已收藏');
    case 'gen':
      return generator();
    case 'roll':
      return roll();
    case 'copyGen':
      return copy(genState.value, epoch, null, '密码');
    case 'use':
      edit({ ...empty(), platform: genState.name, pass: genState.value }, true);
      dirty = true;
      return;
    case 'make':
      if (!val('pass') || confirm('替换当前输入的密码？保存后生效。')) {
        $('#pass').value = generate();
        dirty = true;
        toast('已生成 20 位密码');
      }
      return;
    case 'add':
      return edit(empty(), true);
    case 'edit':
      return edit(d);
    case 'addField':
      $('#customs').insertAdjacentHTML('beforeend', custom());
      $('.custom:last-child input').focus();
      return;
    case 'remove':
      b.closest('.custom').remove();
      dirty = true;
      return;
    case 'copy':
      return copy(getVal(d, v), token, d);
    case 'openSite': {
      const site = websiteUrl(v);
      if (!site) return toast('网站地址无效');
      if(!prompt('site',site))toast('请安装可打开此链接的浏览器');
      return;
    }
    case 'code':
      return copy(await otp(d.totp), token, d);
    case 'reveal': {
      let n = b.closest('.field').querySelector('.value');
      if (!n.classList.contains('masked')) {
        n.textContent = '••••••••••••';
        n.classList.add('masked');
        b.innerHTML = I('Eye');
        return;
      }
      n.textContent = getVal(d, v);
      n.classList.remove('masked');
      b.innerHTML = I('EyeOff');
      setTimeout(() => {
        if (n.isConnected) {
          n.textContent = '••••••••••••';
          n.classList.add('masked');
          b.innerHTML = I('Eye');
        }
      }, 15000);
      return;
    }
    case 'more':
      return modal(
        '更多操作',
        option('duplicate', '复制为新账号', 'Copy') +
          option('trash', '移至回收站', 'Trash2', '', 'danger'),
      );
    case 'duplicate':
      return edit(
        { ...d, uid: uid(), name: (d.name || d.platform) + ' 副本', legacyRaw: '', refs: [], history: [], fav: false },
        true,
      );
    case 'trash':
      return modal(
        '移至回收站？',
        info(label(d) + ' 可在回收站中恢复。'),
        action('close', '取消', 'secondary') + action('ok', '移至回收站', 'primary red'),
        () => patch({ trash: now() }, '已移至回收站', () => (opened = false)),
      );
    case 'restore':
      return patch({ trash: 0 }, '已恢复', () => (opened = false));
    case 'erase':
      return modal(
        '永久删除？',
        info('将从当前密码库永久删除「' + label(d) + '」。已有历史备份仍会保留此项。'),
        action('close', '取消', 'secondary') + action('ok', '永久删除', 'primary red'),
        () =>
          commit(
            { ...db, rows: db.rows.filter((x) => x.uid !== selected) },
            '已删除',
            () => (opened = false),
          ),
      );
    case 'clearTrash': {
      const count = db.rows.filter((x) => x.trash).length;
      if (!count) return toast('回收站已经是空的');
      return modal(
        '清空回收站？',
        info(`将永久删除回收站中的 ${count} 条记录，此操作无法撤销。NAS 历史备份中可能仍保留这些记录。`) +
          info('建议先确认重要记录已恢复或已备份。'),
        action('close', '取消', 'secondary') +
          action('confirmClearTrash', '永久清空', 'primary red', 'Trash2'),
      );
    }
    case 'confirmClearTrash': {
      const count = db.rows.filter((x) => x.trash).length;
      return commit(
        { ...db, rows: db.rows.filter((x) => !x.trash) },
        `已清空回收站（${count} 条）`,
        () => {
          activePanel = 'trash';
          opened = false;
        },
      );
    }
  }
}
document.addEventListener('click', async (e) => {
  let b = e.target.closest('[data-a]');
  if (!b || busy) return;
  let a = b.dataset.a,
    token = epoch;
  if (a === 'sync' || a === 'syncNow') {
    await run(a);
    return;
  }
  busy = true;
  document.body.classList.add('working');
  try {
    await run(a, b.dataset.v, b);
  } catch (error) {
    if (token === epoch && a === 'submit')
      logEvent({connect:'设备认证',create:'创建主密码',unlock:'解锁密码库',offline:'离线解锁'}[b.dataset.v] || '登录', '失败');
    if (token === epoch && error.status === 401 && a === 'submit' && b.dataset.v !== 'connect') {
      gate('connect');
      return;
    }
    if (token === epoch) {
      let n = sheet.open ? $('#sheet .error') : $('.gatecard .error');
      if (n) n.textContent = error.message;
      else toast(error.message);
    }
  } finally {
    busy = false;
    syncBack();
    document.body.classList.remove('working');
  }
});
document.addEventListener('keydown', (e) => {
  if (e.isComposing) return;
  if (e.key === 'Enter' && !db && e.target.tagName === 'INPUT') {
    e.preventDefault();
    $('[data-a=submit]')?.click();
  }
  if (!db) return;
  if (sheet.open) {
    if ((e.ctrlKey || e.metaKey) && e.key === 'Enter') $('#sheet [data-a=ok]')?.click();
    return;
  }
  if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
    e.preventDefault();
    root.classList.remove('opened');
    opened = false;
    if (selectedBatch) toggleSelect();
    if (!$('#query')) go('all');
    $('#query').focus();
    $('#query').select();
  }
  if (e.key === 'Escape') {
    if (
      mobile.matches &&
      (opened || selectedBatch || mode === savedMode || (mode === 'me' && activePanel))
    )
      navigateBack();
    else if (opened) run('back');
    else if (q) run('clear');
  }
  if (!mobile.matches && ['ArrowDown', 'ArrowUp'].includes(e.key)) {
    let r = $('.record.selected'),
      n = e.key === 'ArrowDown' ? r?.nextElementSibling : r?.previousElementSibling;
    if (n) {
      e.preventDefault();
      openItem(n.dataset.v);
      n.scrollIntoView({ block: 'nearest' });
    }
  }
});
for (let name of ['keydown', 'pointerdown', 'wheel', 'touchstart'])
  document.addEventListener(
    name,
    () => {
      if (db && now() - last >= db.timeout * 60000) lock();
      last = now();
    },
    { passive: true, capture: true },
  );
document.addEventListener('visibilitychange', () => {
  if (document.hidden) {
    document.body.classList.add('away');
    if (db) {
      detail();
      for (let x of $$('input[type=text]'))
        if (x.parentNode.querySelector('[data-a=see]')) x.type = 'password';
    }
  } else {
    if (db && now() - last >= db.timeout * 60000) lock();
    document.body.classList.remove('away');
    tick();
    refresh();
  }
});
window.addEventListener('pagehide', () => {
  if (db) lock();
});
window.addEventListener('beforeunload', (e) => {
  if ((((dirty || busy) && db) || failed || draftBox) && !demo) {
    e.preventDefault();
    e.returnValue = '';
  }
});
sheet.addEventListener('cancel', (e) => {
  if (busy) e.preventDefault();
});
setInterval(tick, 1000);
setInterval(() => {
  if (!document.hidden) refresh();
}, 12000);
boot();
