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
change("views.js", "个人版 · "+Path("../VERSION").read_text().strip(), "iOS · 1.0.2")
change("navigation.js", "密码集 "+Path("../VERSION").read_text().strip()+" · 个人版", "密码集 · iOS 1.0.2")
with (out / "app.css").open("a", encoding="utf-8") as style:
    style.write("""
.serverBox{background:#edf4ff;padding:16px 16px 6px;border-radius:20px;margin:0 0 12px}
.serverBox small{display:block;overflow-wrap:anywhere;margin-top:6px;color:var(--muted)}
.serverBox .quiet{padding:0;color:var(--blue)}
input,textarea,select{font-size:16px!important}
@media(max-width:760px){.dock{margin-bottom:4px}}
""")
