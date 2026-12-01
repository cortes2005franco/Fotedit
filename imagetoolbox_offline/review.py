"""Review pinned third-party source without running it."""
from pathlib import Path
import re
import sys
import xml.etree.ElementTree as ET

src=Path(sys.argv[1]).resolve()
out=Path(sys.argv[2]).resolve()
out.mkdir(parents=True,exist_ok=True)
android="http://schemas.android.com/apk/res/android"
tools="http://schemas.android.com/tools"
ET.register_namespace("android",android)
ET.register_namespace("tools",tools)
a=lambda n:f"{{{android}}}{n}"
t=lambda n:f"{{{tools}}}{n}"
blocked={
    "android.permission."+n for n in (
        "INTERNET","ACCESS_NETWORK_STATE","ACCESS_WIFI_STATE","CHANGE_WIFI_STATE",
        "READ_CONTACTS","WRITE_CONTACTS","GET_ACCOUNTS","ACCESS_MEDIA_LOCATION",
        "ACCESS_FINE_LOCATION","ACCESS_COARSE_LOCATION","ACCESS_BACKGROUND_LOCATION",
        "MANAGE_EXTERNAL_STORAGE","READ_PHONE_STATE","READ_PHONE_NUMBERS",
        "READ_SMS","SEND_SMS","RECEIVE_SMS","RECORD_AUDIO","QUERY_ALL_PACKAGES",
        "FOREGROUND_SERVICE_MEDIA_PROJECTION","PROJECT_MEDIA",
        "ACCESS_ADSERVICES_AD_ID","ACCESS_ADSERVICES_ATTRIBUTION",
        "ACCESS_ADSERVICES_TOPICS","ACCESS_ADSERVICES_CUSTOM_AUDIENCE"
    )
}|{"com.google.android.gms.permission.AD_ID"}
manifests=[]
for p in sorted(src.rglob("AndroidManifest.xml")):
    tree=ET.parse(p)
    for el in tree.getroot():
        if el.tag.startswith("uses-permission"):
            manifests.append(f"{p.relative_to(src)}\t{el.get(a('name'))}\t{el.get(t('node'),'declare')}")
(out/"permisos-originales.tsv").write_text("\n".join(manifests)+"\n")
modules=sorted(str(p.relative_to(src)) for p in src.glob("feature/*") if p.is_dir())
(out/"modulos.txt").write_text("\n".join(modules)+"\n")
dependencies=[]
for p in sorted(src.rglob("*")):
    if p.is_file() and (p.name in ("libs.versions.toml","build.gradle.kts","settings.gradle.kts","gradle-wrapper.properties") or p.suffix==".toml"):
        dependencies.append(f"===== {p.relative_to(src)} =====\n"+p.read_text(errors="replace"))
(out/"dependencias-declaradas.txt").write_text("\n\n".join(dependencies))
pattern=re.compile(r"firebase|crashlytics|analytics|okhttp|retrofit|https?://|loadNetImage|neuralTools|aiTools|advertisingId|ACTION_VIEW|startActivity|socket|WebView",re.I)
matches=[]
for p in sorted(src.rglob("*")):
    if p.suffix not in (".kt",".java",".kts",".toml",".xml",".cpp",".c",".h",".rs"): continue
    if p.stat().st_size>2_000_000: continue
    for i,line in enumerate(p.read_text(errors="replace").splitlines(),1):
        if pattern.search(line) and not line.lstrip().startswith(("//","*","~")):
            matches.append(f"{p.relative_to(src)}:{i}: {line[:500]}")
(out/"referencias-para-revision.txt").write_text("\n".join(matches)+"\n")
p=src/"app/src/main/AndroidManifest.xml"
tree=ET.parse(p);root=tree.getroot()
for el in list(root):
    if el.tag.startswith("uses-permission") and el.get(a("name")) in blocked:
        root.remove(el)
for name in sorted(blocked):
    ET.SubElement(root,"uses-permission",{a("name"):name,t("node"):"remove"})
app=root.find("application")
assert app is not None
app.set(a("allowBackup"),"false")
app.set(a("usesCleartextTraffic"),"false")
app.attrib.pop(a("requestLegacyExternalStorage"),None)
for el in list(app):
    if el.tag=="profileable": app.remove(el)
tree.write(p,encoding="utf-8",xml_declaration=True)
for el in root:
    if el.tag.startswith("uses-permission") and el.get(a("name")) in blocked:
        assert el.get(t("node"))=="remove"
assert app.get(a("allowBackup"))=="false"
assert app.get(a("usesCleartextTraffic"))=="false"
(out/"AndroidManifest-propuesto.xml").write_bytes(p.read_bytes())
(out/"estado.txt").write_text("Inspección estática y parche inicial del manifiesto fuente. No se ha compilado, ejecutado ni auditado completamente el programa. Los módulos de IA y las rutas de red siguen pendientes de eliminar. No usar como APK de producción.\n")
print(f"Inventario: {len(manifests)} declaraciones, {len(modules)} módulos y {len(matches)} referencias para revisión.")
