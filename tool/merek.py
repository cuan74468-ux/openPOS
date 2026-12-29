"""Sync the visible product name only. Never rename a shop or the APK channel."""
import argparse
import json
import re
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("--check", action="store_true", help="check without writing")
args = parser.parse_args()
brand = json.loads(Path("assets/brand/identity.json").read_text())
name, publisher = brand["name"], brand["publisher"]
for value, limit in ((name, 30), (publisher, 45)):
    if not (isinstance(value, str) and 2 <= len(value) <= limit and
            re.fullmatch(r"[A-Za-z0-9]+(?: [A-Za-z0-9]+)*", value)):
        raise SystemExit("Gunakan huruf Latin, angka dan spasi untuk merek.")
locale = Path("lib/l10n/pos_locale.dart").read_text()
old = re.search(r"const kasirName = indonesiaOnly \? '([^']+)'", locale)[1]
owner = re.search(r"const kasirPublisher = '([^']+)'", locale)[1]
if any(a in b or b in a for a in (name, old) for b in (publisher, owner)):
    raise SystemExit("Nama merek dan penerbit harus berbeda dan tidak saling memuat.")
# Deliberately exclude signatures, URLs, archive names, upstream English
# strings, store data, release history and identity-bearing technical keys.
paths = [
    "lib/l10n/pos_locale.dart", "lib/l10n/app_id.arb", "pubspec.yaml",
    "android/app/src/main/AndroidManifest.xml", "ios/Runner/Info.plist",
    "macos/Runner/Configs/AppInfo.xcconfig", "macos/Runner.xcodeproj/project.pbxproj",
    "macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme",
    "test/l10n/identitas_lokal_test.dart", "test/l10n/pos_locale_test.dart",
    "test/l10n/warung_test.dart", "tool/TandaTangani.ps1", "tool/uji_pembaruan_186.py",
    "lib/core/theme/app_theme.dart", "test/core/theme/brand_contrast_test.dart",
    "integration_test/tangkapan_layar_test.dart", "README.md",
    "landing/index.html", "landing/pembaruan/index.html",
    "docs/build-android.md", "docs/operasional.md",
    ".github/workflows/kasir-offline.yml", ".github/workflows/landing-pages.yml",
    ".github/workflows/rilis-bertanda-tangan.yml", ".github/workflows/tangkapan-layar.yml",
]
updates = {}
for f in paths:
    text = Path(f).read_text()
    if old not in text:
        raise SystemExit("Nama aplikasi tidak konsisten di " + f)
    changed = text.replace(old, name).replace(owner, publisher)
    if text != changed:
        updates[f] = changed
if args.check and updates:
    raise SystemExit("Perbarui nama di " + ", ".join(updates))
if args.check:
    label = 'android:label="' + name + '"'
    assert label in Path("android/app/src/main/AndroidManifest.xml").read_text()
    assert json.loads(Path("lib/l10n/app_id.arb").read_text())["openPosOffline"].startswith(name + " • ")
    assert Path("landing/wordmark.png").read_bytes() == Path("assets/images/wordmark.png").read_bytes()
    assert "assets/images/struk.png" not in Path("pubspec.yaml").read_text()
else:
    for path, data in updates.items():
        Path(path).write_text(data)
print(name, publisher, "OK", len(paths), "files")
