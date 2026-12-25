"""Check release metadata, or advance one decimal step with --next."""
from pathlib import Path
import argparse
import re

ROOT = Path(__file__).resolve().parent


def advance(version):
    major, minor, patch = map(int, version.split("."))
    major, rest = divmod(100 * major + 10 * minor + patch + 1, 100)
    return f"{major}.{rest // 10}.{rest % 10}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--next", action="store_true", help="Advance the version in release files")
    args = parser.parse_args()
    version = (ROOT / "VERSION").read_text(encoding="utf8").strip()
    if not re.fullmatch(r"(0|[1-9][0-9]*)\.[0-9]\.[0-9]", version):
        raise SystemExit("Invalid decimal version in VERSION")
    new = advance(version) if args.next else version
    markers = {
        "main.go": "Mimaji ",
        "public/app.js": "密码集 ",
        "public/navigation.js": "密码集 ",
        "public/views.js": "个人版 · ",
        "compose.yaml": "image: mimaji:",
        "Dockerfile": 'org.opencontainers.image.version="',
        "README.md": "# 密码集 ",
    }
    edits = {}
    for name, marker in markers.items():
        path = ROOT / name
        content = path.read_text(encoding="utf8")
        if content.count(marker + version) != 1:
            raise SystemExit(f"Expected {marker}{version} once in {name}")
        edits[path] = content.replace(version, new)
    if args.next:
        edits[ROOT / "VERSION"] = new + "\n"
        for path, content in edits.items():
            path.write_text(content, encoding="utf8", newline="\n")
    print(new)


if __name__ == "__main__":
    main()
