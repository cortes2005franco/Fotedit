#!/usr/bin/env bash
set -euo pipefail
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
flutter create --project-name fotedit --org com.fotedit --platforms android,ios "$tmp/fotedit"
for dir in android ios; do
  if [ ! -d "$dir" ]; then cp -R "$tmp/fotedit/$dir" "$dir"; fi
done
python3 - <<'PY'
from pathlib import Path
import plistlib
m=Path('android/app/src/main/AndroidManifest.xml')
s=m.read_text()
if 'WRITE_EXTERNAL_STORAGE' not in s:
    s=s.replace('<application', '<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="28" />\n    <application', 1)
s=s.replace('android:label="fotedit"','android:label="Fotedit"')
s=s.replace('<manifest ', '<manifest xmlns:tools="http://schemas.android.com/tools" ', 1) if 'xmlns:tools' not in s else s
s=s.replace('<application', '<uses-permission android:name="android.permission.INTERNET" tools:node="remove" />\n    <application android:allowBackup="false"',1)
m.write_text(s)
p=Path('ios/Runner/Info.plist')
with p.open('rb') as f: d=plistlib.load(f)
d.update({'NSPhotoLibraryUsageDescription':'Seleccionar fotografías y videos para editar.', 'NSPhotoLibraryAddUsageDescription':'Guardar imágenes exportadas.', 'NSCameraUsageDescription':'Tomar fotografías para editar.'})
with p.open('wb') as f: plistlib.dump(d,f)
PY
