from pathlib import Path
import xml.etree.ElementTree as ET

manifest = Path("android/app/src/main/AndroidManifest.xml")
if not manifest.exists():
    raise SystemExit(f"Android manifest not found: {manifest}")

tree = ET.parse(manifest)
root = tree.getroot()
android_ns = "{http://schemas.android.com/apk/res/android}"
permission_name = "android.permission.INTERNET"

for permission in root.findall("uses-permission"):
    if permission.get(android_ns + "name") == permission_name:
        print("INTERNET permission already present.")
        break
else:
    permission = ET.Element("uses-permission")
    permission.set(android_ns + "name", permission_name)
    root.insert(0, permission)
    tree.write(manifest, encoding="utf-8", xml_declaration=True)
    print("Added INTERNET permission.")
