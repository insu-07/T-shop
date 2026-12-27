from pathlib import Path
import xml.etree.ElementTree as ET

ANDROID_NS = "http://schemas.android.com/apk/res/android"
ET.register_namespace("android", ANDROID_NS)
A = f"{{{ANDROID_NS}}}"

manifest_path = Path("android/app/src/main/AndroidManifest.xml")
if not manifest_path.exists():
    raise SystemExit(f"Android manifest not found: {manifest_path}")

tree = ET.parse(manifest_path)
root = tree.getroot()

# Ensure the app uses the current Android embedding, not the removed v1 classes.
application = root.find("application")
if application is None:
    raise SystemExit("AndroidManifest.xml has no <application> element.")

app_name = application.get(A + "name", "")
if app_name.startswith("io.flutter.app.") or not app_name:
    application.set(A + "name", "${applicationName}")

# Flutter v2 embedding marker.
for item in list(application.findall("meta-data")):
    if item.get(A + "name") == "flutterEmbedding":
        application.remove(item)
metadata = ET.SubElement(application, "meta-data")
metadata.set(A + "name", "flutterEmbedding")
metadata.set(A + "value", "2")

# Ensure internet access is declared exactly once.
for item in list(root.findall("uses-permission")):
    if item.get(A + "name") == "android.permission.INTERNET":
        root.remove(item)
permission = ET.Element("uses-permission")
permission.set(A + "name", "android.permission.INTERNET")
root.insert(0, permission)

tree.write(manifest_path, encoding="utf-8", xml_declaration=True)

# Regenerate a known v2 MainActivity for the package created by flutter create.
activity_path = Path("android/app/src/main/kotlin/com/example/t_shop/MainActivity.kt")
activity_path.parent.mkdir(parents=True, exist_ok=True)
activity_path.write_text(
    "package com.example.t_shop\n\n"
    "import io.flutter.embedding.android.FlutterActivity\n\n"
    "class MainActivity : FlutterActivity()\n",
    encoding="utf-8",
)

# Fail early with a clear message if any v1 embedding references remain.
manifest_text = manifest_path.read_text(encoding="utf-8")
if "io.flutter.app." in manifest_text or "io.flutter.view." in manifest_text:
    raise SystemExit("Legacy Android v1 embedding reference remains in manifest.")

print("Android v2 embedding and INTERNET permission verified.")
