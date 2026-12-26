"""Bundle the same phone interface as the web edition, with no remote scripts."""
from pathlib import Path
import shutil
import sys

out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
for path in Path("../public").iterdir():
    if path.suffix in {".js", ".css", ".svg", ".txt", ".html"}:
        shutil.copyfile(path, out / path.name)
shutil.copyfile("mobile.js", out / "mobile.js")

def change(file, old, new):
    target = out / file
    content = target.read_text(encoding='utf-8')
    assert old in content, (file, old)
    target.write_text(content.replace(old, new), encoding='utf-8')

change("index.html", "</head>", """<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src file:; style-src file: 'unsafe-inline'; img-src file: data:; connect-src 'none'; frame-src 'none'; form-action 'none'; base-uri 'none'"></head>""")
change("index.html", '<div id="shell"></div>', '<div id="shell" class="gate"><main class="gatecard"><img class="mark" src="logo.svg" alt=""><h1>密码集</h1><p>正在打开本机密码库…</p></main></div>')
change("index.html", "</body>", '<script src="mobile.js"></script></body>')
change("app.js", "JSON.parse(localStorage.getItem('mimaji-event-log') || '[]')", "[]")
change("core.js", "return normalize(await unseal(x, await derive(pass, x.salt)));", "return normalize(await native('decode',{box:x,value:pass}));")
change("events.js", "\nboot();", "\n")
change("views.js", "if (!crypto.subtle)", "if (!window.webkit && !crypto.subtle)")
change("views.js", "个人版 · "+Path("../VERSION").read_text().strip(), "iOS · 1.0.4")
change("navigation.js", "密码集 "+Path("../VERSION").read_text().strip()+" · 个人版", "密码集 · iOS 1.0.4")
with (out / "app.css").open("a", encoding="utf-8") as style:
    style.write("""
.serverBox{background:#edf4ff;padding:16px 16px 6px;border-radius:20px;margin:0 0 12px}
.serverBox small{display:block;overflow-wrap:anywhere;margin-top:6px;color:var(--muted)}
.serverBox .quiet{padding:0;color:var(--blue)}
input,textarea,select{font-size:16px!important}
@media(max-width:760px){.dock{margin-bottom:4px}}
""")

with (out / "app.css").open("a",encoding="utf-8") as style:
    style.write('/* Mobile shells own the safe-area margins. */\n:root{--blue:#2176ed;--muted:#65728a;--safe:0px;-webkit-text-size-adjust:100%}\nbody,body #shell,.listpane,.gate,.phoneHead{background:#eff4fc!important}\nbody #shell.gate{background:linear-gradient(#eff4fc,#e4edfc 55%,#eff4fc)!important}\ninput:focus,textarea:focus,select:focus{outline:none!important;caret-color:#2176ed}\n.input>div:focus-within,.phoneHead .search:focus-within,.search:focus-within,textarea:focus,select:focus{\n background:#fff!important;box-shadow:inset 0 0 0 1px #64799936,0 3px 12px #324e8110!important}\n@media(max-width:760px){\n .phoneHead h1{letter-spacing:-.6px;font-weight:700}\n .phoneHead .search{background:#dfe7f3b8;box-shadow:none;border:0}\n .listpane .dock{background:#ffffffdb;box-shadow:0 6px 24px #2f4f8520,inset 0 1px 0 #fff}\n .listpane .dock button.on{background:#e6f0ff;color:#186ae1}\n .chips{scroll-padding-inline:16px}\n .record .grow{min-width:0}\n}\n@media(max-width:760px) and (min-height:520px){\n .phoneHead{padding-top:12px}\n .phoneHead h1{font-size:clamp(24px,7vw,29px)}\n .phoneHead .search{height:44px;border-radius:15px}\n}\n')

with (out / "app.css").open("a", encoding="utf-8") as style:
    style.write('\nhtml,body,#shell,.listpane,#detail{background-color:#eff4fc!important}\nbody #shell.gate,#shell #detail{background:#eff4fc!important}\n.listpane .dock{box-shadow:0 2px 8px #324e810c,inset 0 1px 0 white;margin-bottom:10px}\n@media (max-width:760px),(max-width:1024px) and (max-height:560px) and (pointer:coarse){\n .listpane:has(#query:focus) .dock,.listpane:has(#genName:focus) .dock{display:flex}\n html.typing .listpane:has(:is(#query,#genName):focus) .dock{display:none}\n html.typing #records{padding-bottom:calc(24px + var(--covered,0px))}\n .listpane .saveline input{font-size:16px;min-width:0}\n .saveline{scroll-margin-block:20px}\n}\n')
change("phone.js", 'id="genName"', 'id="genName" enterkeyhint="done"')
