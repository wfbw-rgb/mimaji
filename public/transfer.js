function importCSV() {
  modal(
    '导入 CSV',
    info(
      '选择带表头的 UTF-8 文件，支持账号、密码、网站、名称、备注、分组和 TOTP。密码保留空格，不自动识别成网址。',
    ) +
      '<input id="csvfile" type="file" accept=".csv,.tsv">' +
      info('仅在本地解析。CSV 文件含明文密码，请妥善保管。'),
    action('ok', '检查文件'),
    async () => {
      let f = $('#csvfile').files[0],
        token = epoch;
      need(f && f.size <= 5 * 1024 * 1024, '请选择 5 MB 以内的 CSV 文件');
      let text = await f.text();
      if (epoch !== token) return;
      let lines;
      try {
        lines = csvTable(
          text.replace(/^\uFEFF/, ''),
          text.split(/\r?\n/)[0].includes('\t') ? '\t' : ',',
        );
      } catch {
        throw Error('请检查 CSV 的引号和分隔符');
      }
      const names = {
        platform: ['platform', '平台', '网站名称', 'service'],
        name: ['名称', 'name', 'title', '编号'],
        user: ['账号', '用户名', '邮箱', 'username', 'user', 'login_username', 'email', '登录名'],
        pass: ['密码', 'password', 'pass', 'login_password'],
        totp: ['2fa', '2fa 密钥', 'totp', 'login_totp', 'otp'],
        note: ['备注', 'notes', 'note'],
        link: ['网站', '网址', 'url', 'link', 'login_uri', '地址'],
        group: ['分组', 'group', 'folder'],
        tags: ['标签', 'tags'],
      };
      const head = lines.shift() || [],
        keys = head.map((s) =>
          Object.keys(names).find((k) => names[k].includes(s.trim().toLowerCase())),
        );
      need(keys.includes('pass') || keys.includes('user'), '未找到账号或密码列，请检查第一行表头');
      const list = [],
        bad = [],
        invalid = [];
      const sig = (r) =>
        JSON.stringify([
          r.platform,
          r.name,
          r.user,
          r.pass,
          r.link,
          r.totp,
          r.fields,
          r.note,
          r.group,
          r.tags,
        ]);
      let known = new Set(db.rows.map(sig)),
        duplicates = 0;
      lines.forEach((cells, i) => {
        if (cells.length !== keys.length) {
          bad.push(i + 2);
          return;
        }
        let r = empty();
        cells.forEach((v, j) => {
          if (!v) return;
          let k = keys[j];
          if (k && !r[k]) r[k] = v;
          else r.fields.push({ name: head[j] || '附加信息', value: v, secret: true });
        });
        if (!r.platform && r.name) {
          r.platform = r.name;
          r.name = '';
        }
        if (!r.platform && r.link)
          try {
            r.platform = new URL(r.link).hostname;
          } catch {}
        r.platform = r.platform || '未分类';
        if (r.totp)
          try {
            otpConfig(r.totp);
          } catch {
            invalid.push(i + 2);
          }
        if (known.has(sig(r))) {
          duplicates++;
          return;
        }
        known.add(sig(r));
        r.changed = now();
        list.push(r);
      });
      need(!bad.length, '以下行列数不一致，请修正后重试。行号 ' + bad.slice(0, 12).join('、'));
      need(!invalid.length, '以下行的 TOTP 无效，请修正后重试。行号 ' + invalid.slice(0, 12).join('、'));
      modal(
        '确认导入',
        info(
          '可新增 ' +
            list.length +
            ' 条，空密码 ' +
            list.filter((r) => !r.pass).length +
            ' 条，跳过重复 ' +
            duplicates +
            ' 条。相同账号的不同密码将分别保留。',
        ) +
          info(
            '列映射顺序为 ' +
              keys
                .map(
                  (k) =>
                    ({
                      name: '名称',
                      platform: '平台',
                      pass: '密码',
                      user: '账号',
                      link: '网址',
                      note: '备注',
                      group: '分组',
                      tags: '标签',
                      totp: '验证码密钥',
                    })[k] || '保密字段',
                )
                .join('、'),
          ),
        list.length ? action('ok', '确认导入') : action('close', '关闭'),
        () =>
          commit({ ...db, rows: [...db.rows, ...list] }, '导入完成', () => {
            if (mobile.matches && mode === 'me') return;
            mode = 'all';
            q = selected = '';
            opened = false;
          }),
      );
    },
  );
}

function batchDialog() {
  const rows =
    mode === 'me' ? subset('all') : $$('.record').map((n) => db.rows.find((x) => x.uid === n.dataset.v));
  need(rows.length, '请先选择有记录的分类');
  modal(
    '批量整理',
    action('pickall', '全选或取消全选', 'quiet', 'CheckCheck') +
      rows
        .map(
          (r) =>
            `<label class="check"><input type="checkbox" data-batch="${r.uid}"><span class="clip">${esc(label(r))} · ${esc(isHidden() ? '••••' : sub(r))}</span></label>`,
        )
        .join(''),
    mode === 'trash'
      ? action('batchRestore', '恢复')
      : action('batchTrash', '回收站', 'secondary') +
          action('batchFav', '收藏', 'secondary') +
          action('batchGroup', '分组'),
  );
}
function doBatch(a) {
  let ids = selectedBatch
    ? new Set(selectedBatch)
    : new Set($$('[data-batch]:checked').map((x) => x.dataset.batch));
  need(ids.size, '请先选择记录');
  let msg = {
    batchFav: '加入收藏',
    batchGroup: '移动分组',
    batchTrash: '移至回收站',
    batchRestore: '恢复记录',
  }[a];
  modal(
    msg,
    info('将对选中的 ' + ids.size + ' 条记录执行操作。') +
      (a === 'batchGroup' ? input('dest', '分组名称', '', '选择或输入新分组，留空移出分组').replace('<input ', '<input list="knownGroups" ') + '<datalist id="knownGroups">'+groupNames().map(g=>'<option value="'+esc(g)+'"></option>').join('')+'</datalist>' : ''),
    action('ok', '确定'),
    () =>
      commit(
        {
          ...db,
          rows: db.rows.map((r) =>
            ids.has(r.uid)
              ? {
                  ...r,
                  ...(a === 'batchGroup'
                    ? { group: val('dest').trim() }
                    : a === 'batchFav'
                      ? { fav: true }
                      : { trash: a === 'batchTrash' ? now() : 0 }),
                }
              : r,
          ),
        },
        '操作完成',
        () => {
          selectedBatch = null;
        },
      ),
  );
}
function csvTable(src, sep) {
  let quoted = false,
    lines = [],
    row = [],
    txt = '';
  for (let i = 0; i < src.length; i++) {
    let c = src[i];
    if (c === '"') {
      if (quoted && src[i + 1] === '"') {
        txt += '"';
        i++;
      } else if (quoted || !txt) quoted = !quoted;
      else txt += c;
    } else if (c === sep && !quoted) {
      row.push(txt);
      txt = '';
    } else if ((c === '\r' || c === '\n') && !quoted) {
      if (c === '\r' && src[i + 1] === '\n') i++;
      row.push(txt);
      if (row.some((x) => x.trim())) lines.push(row);
      row = [];
      txt = '';
    } else txt += c;
  }
  if (quoted) throw Error();
  row.push(txt);
  if (row.some((x) => x.trim())) lines.push(row);
  return lines;
}
function holdEditor() {
  let r = { ...editorSource.d };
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
    'pass',
    'note',
  ])
    r[k] = val(k);
  const choice=val('groupChoice');
  r.group=choice==='__new_group__'?val('newGroup').trim():choice.slice(6);
  r.icon = val('brandId');
  if ($('#removeLegacy')?.checked){r.refs=[];r.legacyRaw=''}
  r.fields = $$('.custom').map((n) => ({
    name: n.querySelector('input').value,
    value: n.querySelector('textarea').value,
    secret: n.querySelector('[type=checkbox]').checked,
  }));
  draftBox = seal({ r, isNew: editorSource.isNew, etag }, key, salt).catch(() => null);
}
async function resumeEditor(held, k, version) {
  const token = epoch;
  try {
    const { r, isNew, etag: previous } = await unseal(await held, k);
    if (epoch !== token) return;
    draftBox = null;
    if (previous !== version) {
      edit({ ...r, uid: uid(), name: (r.name || r.platform) + ' · 草稿' }, true);
      toast('原库已变化，已作为新记录恢复');
    } else {
      selected = r.uid;
      edit(r, isNew);
      toast('已恢复未保存的编辑');
    }
    dirty = true;
  } catch {
    if (epoch === token) {
      draftBox = null;
      toast('主密码已变更或暂存失败，无法恢复草稿');
    }
  }
}
