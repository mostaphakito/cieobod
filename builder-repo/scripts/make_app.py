"""يحوّل مواصفات JSON (من متغير البيئة CONFIG_B64) إلى مشروع Flutter جاهز للبناء.
الاستخدام:  python3 scripts/make_app.py <مجلد مشروع flutter create> [--no-pub]
المواصفات تُعامل كبيانات فقط: تُنظَّف ثم تُدمج في ملف config.dart مرمَّزة base64، فلا تُنفَّذ كشيفرة."""
import base64
import html
import json
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from appspec import normalize_spec  # noqa: E402

ROOT = os.path.dirname(HERE)


def main():
    proj = sys.argv[1]
    no_pub = "--no-pub" in sys.argv
    raw = json.loads(base64.b64decode(os.environ["CONFIG_B64"]).decode("utf-8"))
    spec = normalize_spec(raw)
    tpl = spec["template"]

    shutil.copy(os.path.join(ROOT, "templates", f"{tpl}.dart"), os.path.join(proj, "lib", "main.dart"))

    cfg_b64 = base64.b64encode(json.dumps(spec, ensure_ascii=False).encode("utf-8")).decode()
    with open(os.path.join(proj, "lib", "config.dart"), "w", encoding="utf-8") as f:
        f.write(f"const String kConfigB64 = '{cfg_b64}';\n")

    # اسم التطبيق الظاهر على الهاتف
    manifest = os.path.join(proj, "android", "app", "src", "main", "AndroidManifest.xml")
    label = re.sub(r"[^\w \-]", "", spec["app_name"], flags=re.UNICODE).strip() or "App"
    with open(manifest, encoding="utf-8") as f:
        xml = f.read()
    xml = re.sub(r'android:label="[^"]*"', lambda m: f'android:label="{html.escape(label)}"', xml, count=1)
    with open(manifest, "w", encoding="utf-8") as f:
        f.write(xml)

    # اختبار القالب الافتراضي يشير إلى MyApp ولا نحتاجه
    shutil.rmtree(os.path.join(proj, "test"), ignore_errors=True)

    if not no_pub:
        deps = [["flutter_localizations", "--sdk=flutter"]]
        if tpl == "collection":
            deps.append(["shared_preferences"])
        for d in deps:
            subprocess.run(["flutter", "pub", "add", *d], cwd=proj, check=True)

    print(f"template={tpl} app={spec['app_name']!r} label={label!r}")


if __name__ == "__main__":
    main()
