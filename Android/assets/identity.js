// Local text badges for services without a catalog logo.
Object.assign(catalog, {
  jd: ['京东', '#eb241b', '', 'JD'],
  pdd: ['拼多多', '#e73426', '', '拼'],
  netease: ['网易邮箱', '#de292e', '', '163'],
  dingtalk: ['钉钉', '#237aff', '', '钉'],
  feishu: ['飞书', '#13a4d8', '', '飞'],
  tmall: ['天猫', '#15151b', '', '猫'],
  xianyu: ['闲鱼', '#ebaa0c', '', '闲'],
  qqmusic: ['QQ音乐', '#0bc57c', '', 'Q音'],
  qqvideo: ['腾讯视频', '#148efc', '', '视'],
  wps: ['WPS', '#eb4542', '', 'W'],
  kuaishou: ['快手', '#fc6609', '', '快'],
  quark: ['夸克', '#376bfb', '', '夸'],
});
const china = {
  jd: '京东|京东商城|京东金融|jd.com|jingdong',
  pdd: '拼多多|pinduoduo|pinduoduo.com|yangkeduo.com',
  netease: '网易邮箱|网易|163|163邮箱|126邮箱|163.com|126.com|yeah.net',
  dingtalk: '钉钉|dingtalk.com',
  feishu: '飞书|飞书文档|feishu.cn|larksuite.com',
  tmall: '天猫|tmall.com',
  xianyu: '闲鱼|goofish.com',
  qqmusic: 'QQ音乐|y.qq.com',
  qqvideo: '腾讯视频|v.qq.com',
  wps: '金山文档|wps.cn|kdocs.cn',
  kuaishou: '快手|kuaishou.com',
  quark: '夸克|夸克网盘|quark.cn',

  tencent: '腾讯|腾讯账号|腾讯帐号|腾讯账户|腾讯企业|tencent.com',
  tencentcloud:
    '腾讯云|腾讯云控制台|腾讯云服务器|腾讯云开发者|腾讯云轻量|cloud.tencent.com|tencentcloud.com|qcloud.com|腾讯云国际站',
  tencentqq: 'QQ|腾讯QQ|QQ邮箱|腾讯邮箱|腾讯企业邮箱|腾讯QQ邮箱|QQ空间|qq.com|foxmail.com',
  wechat:
    '微信|企业微信|微信公众号|微信公众平台|微信支付|微信开放平台|wechat.com|weixin.qq.com|work.weixin.qq.com|weixin.com',
  alibaba: '阿里|阿里巴巴|阿里账号|阿里巴巴国际站|阿里巴巴集团|alibaba.com|1688.com|1688',
  alibabacloud:
    '阿里云|阿里云服务器|阿里云控制台|阿里邮箱|阿里云邮箱|阿里云盘|阿里云国际站|aliyun|aliyun.com|alibabacloud.com|aliyundrive.com|alipan.com|aliyuncs.com',
  taobao: '淘宝|淘宝网|淘宝账号|taobao.com',
  alipay: '支付宝|蚂蚁金服|alipay.com',
  baidu: '百度|百度网盘|百度云|百度智能云|百度账号|百度贴吧|baidu.com|baidubce.com',
  sinaweibo: '微博|新浪微博|新浪|weibo|weibo.com|weibo.cn',
  xiaohongshu: '小红书|rednote|xiaohongshu.com',
  meituan: '美团|美团外卖|meituan.com',
  dazhongdianping: '大众点评|dianping.com',
  bilibili: '哔哩哔哩|B站|bilibili.com',
  zhihu: '知乎|zhihu.com',
  douban: '豆瓣|douban.com',
  neteasecloudmusic: '网易云|网易云音乐|music.163.com',
  bytedance: '字节|字节跳动|bytedance.com',
  tiktok: '抖音|douyin|douyin.com|tiktok.com',
  huawei: '华为|华为云|华为账号|华为帐号|huawei.com|huaweicloud.com',
  xiaomi: '小米|小米账号|小米云|米家|mi.com|xiaomi.com',
  honor: '荣耀|honor.com',
  gitee: '码云|gitee.com',
  juejin: '掘金|稀土掘金|juejin.cn',
  csdn: 'csdn.net',
  oppo: 'oppo.com',
  vivo: 'vivo.com',
  lenovo: '联想|lenovo.com|lenovo.com.cn',
  oneplus: '一加|oneplus.com',
  dji: '大疆|dji.com',
  qnap: '威联通|qnap.com',
  synology: '群晖|群晖NAS|synology.com',
  apple: '苹果|苹果账号|苹果ID|Apple ID|Apple账户|apple.com',
  icloud: '苹果云|icloud.com',
  google: '谷歌|谷歌账号|google.com|google.cn',
  gmail: '谷歌邮箱|gmail.com|mail.google.com',
  googledrive: '谷歌云盘|谷歌网盘|drive.google.com',
  microsoft:
    '微软|微软账号|微软邮箱|hotmail|outlook|office|office365|microsoft.com|live.com|office.com|outlook.com|hotmail.com|microsoftonline.com',
  amazon: '亚马逊|amazon.com|amazon.cn',
  amazonwebservices: 'AWS|亚马逊云|aws.amazon.com',
  openai: 'ChatGPT|chatgpt.com|openai.com',
  github: 'github.com',
  deepseek: '深度求索|deepseek.com',
  qwen: '通义|千问|通义千问|qwen.ai|tongyi.aliyun.com|qianwen.com',
  qilin: '麒麟软件|银河麒麟|KylinSoft|kylinos.cn|openkylin.top',
  uniontech: '统信|统信软件|UOS|deepin.com|uniontech.com',
  harmonyos: '鸿蒙|HarmonyOS|harmonyos.com',
  bilibili: '哔哩哔哩|B站|bilibili.com|bilibili.tv',
  douyin: '抖音|抖音商城|douyin.com',
  tencentdocs: '腾讯文档|docs.qq.com',
  aliwork: '钉钉文档|钉钉办公|dingtalk.com',
  aliyunpan: '阿里云盘|阿里云盘个人版|aliyundrive.com|alipan.com',
  aliexpress: '速卖通|AliExpress|aliexpress.com',
  pinduoduo: '拼多多|拼多多商家|pinduoduo.com',
  jdcloud: '京东云|京东云控制台|jdcloud.com',
  huaweiid: '华为账号|华为帐号|华为应用市场|id1.cloud.huawei.com',
  miid: '小米账号|小米帐号|小米云服务|account.xiaomi.com',
  taptap: 'TapTap|taptap.cn',
  epicgames: 'Epic游戏|Epic Games|epicgames.com',
  ubisoft: '育碧|Ubisoft|ubisoft.com',
  ea: 'EA|Electronic Arts|ea.com',
  playstation: 'PlayStation|索尼PSN|playstation.com',
  xbox: 'Xbox|微软Xbox|xbox.com',
  nintendo: '任天堂|Nintendo|nintendo.com',
  bytedancemall: '抖音商城|douyin.com',
  kuaishouvideo: '快手|kuaishou.com',
  doubao: '豆包|doubao.com',
  zhipu: '智谱|智谱清言|zhipuai.cn|bigmodel.cn',
  hunyuan: '腾讯混元|混元|hunyuan.tencent.com',
  siliconcloud: '硅基流动|siliconflow.cn',
  volcengine: '火山引擎|volcengine.com',
  claude: 'claude.ai',
  googlegemini: 'gemini|gemini.google.com',
  x: '推特|twitter|twitter.com|x.com',
  telegram: '电报|telegram.org|t.me',
  notion: 'notion.so|notion.site',
  netflix: '奈飞|网飞|netflix.com',
  youtube: '油管|youtube.com',
  steam: '蒸汽平台|steampowered.com|steamcommunity.com',
  protonmail: 'proton.me|protonmail.com',
  pinterest: 'pinterest.com',
  sony: '索尼',
  samsung: '三星',
  nintendo: '任天堂',
  asus: '华硕',
  intel: '英特尔',
  nvidia: '英伟达',
  tplink: '普联|tp-link.com|tp-link.com.cn',
  ticktick: '滴答清单|dida365.com',
  huggingface: 'huggingface.co',
  docker: 'docker.com|docker.io',
  tailscale: 'tailscale.com',
  slack: 'slack.com',
  zoom: 'zoom.us',
  cloudflare: 'cloudflare.com',
  figma: 'figma.com',
};
// Keep every known Chinese alias selectable even when no brand SVG is bundled.
// These local text badges make matching deterministic and work offline.
const badgeColors = ['#1677ff', '#e64040', '#0b9c78', '#7848d8', '#e58722', '#2878bd', '#c13e79'];
for (const [id, names] of Object.entries(china)) {
  if (Object.hasOwn(catalog, id)) continue;
  const title = names.split('|')[0];
  const han = Array.from(title.match(/[\u4e00-\u9fff]{1,2}/)?.[0] || '');
  const badge = han.length ? han.join('') : id.slice(0, 2).toUpperCase();
  const color = badgeColors[Object.keys(catalog).length % badgeColors.length];
  catalog[id] = [title, color, '', badge];
}
const fold = (s) =>
  s
    .normalize('NFKC')
    .toLowerCase()
    .replace(/[\s_·-]+/g, '');
const aliases = new Map(),
  hosts = new Map();
for (const [k, [title]] of Object.entries(catalog)) {
  aliases.set(fold(k), k);
  aliases.set(fold(title), k);
  if (/^[a-z0-9]{3,}$/.test(k)) hosts.set(k + '.com', k);
  for (const alt of (china[k] || '').split('|').filter(Boolean)) {
    if (alt.includes('.')) hosts.set(alt, k);
    aliases.set(fold(alt), k);
  }
}
function identify(r) {
  if (Object.hasOwn(catalog, r.icon)) return r.icon;
  const name = label(r).trim();
  for (const input of [r.link, name]) {
    if (!input || !input.includes('.')) continue;
    try {
      const u = new URL(input.includes('://') ? input : 'https://' + input);
      if (!['http:', 'https:'].includes(u.protocol)) continue;
      let h = u.hostname.toLowerCase().replace(/\.$/, '');
      while (h.includes('.')) {
        if (hosts.has(h)) return hosts.get(h);
        h = h.slice(h.indexOf('.') + 1);
      }
    } catch {}
  }
  return aliases.get(fold(name)) || aliases.get(fold(name.split(/[\s·#(（\-_/|｜【]+/)[0])) || '';
}
function websiteUrl(value) {
  const raw = String(value || '').trim();
  if (!raw) return '';
  if (/^(?:javascript|data|file|ftp|mailto|tel|blob):/i.test(raw)) return '';
  const explicit = /^https?:\/\//i.test(raw);
  if (/^[a-z][a-z0-9+.-]*:\/\//i.test(raw) && !explicit) return '';
  const localHost =
    /^(?:localhost|127(?:\.\d{1,3}){3}|10(?:\.\d{1,3}){3}|192\.168(?:\.\d{1,3}){2}|172\.(?:1[6-9]|2\d|3[01])(?:\.\d{1,3}){2})(?::\d+)?(?:[/?#]|$)/i.test(raw);
  const candidate = raw.startsWith('//')
    ? 'https:' + raw
    : explicit
      ? raw
      : (localHost ? 'http://' : 'https://') + raw;
  try {
    const url = new URL(candidate);
    if (!['https:', 'http:'].includes(url.protocol) || url.username || url.password) return '';
    return url.href;
  } catch {
    return '';
  }
}
function siteFor(r) {
  const raw = String(r?.link || '').trim();
  const saved = websiteUrl(raw);
  if (saved) return saved;
  if (raw) return '';
  const id = identify(r);
  const host = (china[id] || '')
    .split('|')
    .find((name) => /^[a-z0-9.-]+\.[a-z]{2,}$/i.test(name));
  return host ? websiteUrl(host) : '';
}
function brandText(id) {
  return (
    (china[id]?.split('|')[0].match(/[\u4e00-\u9fff]/) && china[id].split('|')[0]) ||
    catalog[id]?.[0] ||
    '自动匹配'
  );
}
function chooseBrand() {
  const btnNode = $('#symbol');
  const syncIcon = () => {
    const r = { platform: val('platform'), link: val('link'), icon: val('brandId') };
    const id = identify(r);
    btnNode.innerHTML =
      tile(r) +
      '<span class="grow">图标<small>' +
      esc(val('brandId') ? brandText(id) : '自动匹配' + (id ? ' · ' + brandText(id) : '')) +
      '</small></span>' +
      I('ChevronDown', 17);
  };
  const render = () => {
    const q = fold(val('brandSearch'));
    let all = Object.keys(catalog).filter((k) => fold(k + catalog[k][0] + (china[k] || '')).includes(q));
    $('#brandOptions').innerHTML =
      all
        .map(
          (k) =>
            `<button type="button" data-a="setBrand" data-v="${k}" title="${esc(brandText(k))}">${tile({ icon: k, platform: k })}<small class="clip">${esc(brandText(k))}</small></button>`,
        )
        .join('') || '<p>没有匹配的图标</p>';
  };
  $('#platform').addEventListener('input', syncIcon);
  $('#link').addEventListener('input', syncIcon);
  $('#brandSearch').oninput = render;
  btnNode.onclick = () => {
    const panel = $('#brandPanel');
    panel.hidden = !panel.hidden;
    if (!panel.hidden) {
      render();
      $('#brandSearch').focus();
    }
  };
  $('#brandPanel').onclick = (e) => {
    const b = e.target.closest('[data-a=setBrand]');
    if (!b) return;
    $('#brandId').value = b.dataset.v;
    $('#brandPanel').hidden = true;
    dirty = true;
    syncIcon();
    btnNode.focus();
  };
  syncIcon();
}
function brandEditor(d) {
  return `<input id="brandId" type="hidden" value="${esc(Object.hasOwn(catalog, d.icon) ? d.icon : '')}"><button type="button" id="symbol"></button><div id="brandPanel" hidden><input id="brandSearch" type="search" placeholder="搜索 ${Object.keys(catalog).length} 个本地图标" autocomplete="off">${action('setBrand', '恢复自动匹配', 'quiet', 'RefreshCw')}<div id="brandOptions"></div></div>`;
}
