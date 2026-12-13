"""مواصفات التطبيق: التحقق والتنظيف والوصف. نسخة مطابقة موجودة في مستودع البنّاء."""
import colorsys
import json
import re

TEMPLATES = ("collection", "showcase")
FIELD_TYPES = ("text", "note", "number", "date", "checkbox", "choice")
ICONS = ("home", "info", "star", "phone", "mail", "location", "list",
         "person", "shop", "book", "settings", "favorite")
BLOCKS = ("heading", "text", "card", "list", "divider")
HEX = re.compile(r"^#[0-9A-Fa-f]{6}$")

CATALOG_TEXT = (
    "القوالب المتاحة حالياً (التطبيق يُبنى كملف APK أصلي لأندرويد، يعمل بدون إنترنت ولا خادم):\n"
    "1) collection: تطبيق لإدارة قائمة عناصر محفوظة على الجهاز (مهام، ملاحظات، مصاريف، عادات، "
    "مخزون، وصفات، مواعيد...). يدعم إضافة وتعديل وحذف العناصر، حقولاً مخصصة (نص، ملاحظة طويلة، رقم، "
    "تاريخ، مربع إنجاز، اختيار من قائمة)، تصنيفات، بحثاً، إحصائيات بسيطة (العدد، مجموع الأرقام، المنجز)، "
    "عرض قائمة أو بطاقات، وألواناً وثيماً فاتحاً أو داكناً.\n"
    "2) showcase: تطبيق عرض معلومات ثابتة بعدة صفحات مع شريط تنقل سفلي (تعريف بنشاط أو متجر، دليل، "
    "سيرة ذاتية، كتالوج بسيط، تعليمات): عناوين ونصوص وبطاقات وقوائم.\n"
    "غير مدعوم حالياً: حسابات وتسجيل دخول، إنترنت وخوادم وقواعد بيانات مشتركة، دفع، إشعارات، "
    "خرائط، كاميرا، مزامنة بين الأجهزة، ألعاب."
)


def _s(v, n, default=""):
    s = str(v if v is not None else default)
    s = re.sub(r"[\x00-\x1f\x7f]", " ", s).strip()
    return s[:n]


def _b(v, default):
    if isinstance(v, bool):
        return v
    if isinstance(v, str):
        low = v.strip().lower()
        if low in ("false", "0", "no", "لا"):
            return False
        if low in ("true", "1", "yes", "نعم"):
            return True
    return default


def _color(v, default):
    v = _s(v, 7)
    return v.upper() if HEX.match(v) else default


def _norm_collection(c, lang):
    c = c if isinstance(c, dict) else {}
    ar = lang == "ar"
    fields = []
    for f in (c.get("fields") or [])[:8]:
        if not isinstance(f, dict):
            continue
        typ = f.get("type") if f.get("type") in FIELD_TYPES else "text"
        label = _s(f.get("label"), 24)
        if not label:
            continue
        fd = {"label": label, "type": typ}
        if typ == "choice":
            opts = [_s(o, 20) for o in (f.get("options") or [])[:8]]
            opts = [o for o in opts if o]
            if len(opts) < 2:
                fd["type"] = "text"
            else:
                fd["options"] = opts
        fields.append(fd)
    if not fields or fields[0]["type"] != "text":
        fields.insert(0, {"label": "العنوان" if ar else "Title", "type": "text"})
    cats = [_s(x, 20) for x in (c.get("categories") or [])[:8]]
    return {
        "item_singular": _s(c.get("item_singular"), 20) or ("عنصر" if ar else "Item"),
        "item_plural": _s(c.get("item_plural"), 20) or ("العناصر" if ar else "Items"),
        "fields": fields[:6],
        "categories": [x for x in cats if x],
        "number_unit": _s(c.get("number_unit"), 8),
        "show_stats": _b(c.get("show_stats"), True),
        "enable_search": _b(c.get("enable_search"), True),
    }


def _norm_pages(pages, lang):
    ar = lang == "ar"
    out = []
    for i, p in enumerate((pages or [])[:5]):
        if not isinstance(p, dict):
            continue
        blocks = []
        for b in (p.get("blocks") or [])[:12]:
            if not isinstance(b, dict):
                continue
            bt = b.get("type") if b.get("type") in BLOCKS else "text"
            items = [_s(x, 80) for x in (b.get("items") or [])[:8]]
            blocks.append({
                "type": bt,
                "title": _s(b.get("title"), 40),
                "text": _s(b.get("text"), 400),
                "icon": b.get("icon") if b.get("icon") in ICONS else "star",
                "items": [x for x in items if x],
            })
        out.append({
            "title": _s(p.get("title"), 20) or (f"صفحة {i + 1}" if ar else f"Page {i + 1}"),
            "icon": p.get("icon") if p.get("icon") in ICONS else "info",
            "blocks": blocks,
        })
    if not out:
        out = [{"title": "الرئيسية" if ar else "Home", "icon": "home",
                "blocks": [{"type": "heading", "title": "", "text": "مرحباً" if ar else "Welcome",
                            "icon": "star", "items": []}]}]
    return out


def normalize_spec(raw):
    raw = raw if isinstance(raw, dict) else {}
    lang = raw.get("language") if raw.get("language") in ("ar", "en") else "ar"
    t = raw.get("template") if raw.get("template") in TEMPLATES else "collection"
    layout = raw.get("layout")
    spec = {
        "template": t,
        "app_name": _s(raw.get("app_name"), 30) or ("تطبيقي" if lang == "ar" else "My App"),
        "tagline": _s(raw.get("tagline"), 80),
        "language": lang,
        "primary_color": _color(raw.get("primary_color"), "#1E88E5"),
        "accent_color": _color(raw.get("accent_color"), "#FFB300"),
        "theme_mode": raw.get("theme_mode") if raw.get("theme_mode") in ("light", "dark", "system") else "light",
        "corner_style": raw.get("corner_style") if raw.get("corner_style") in ("rounded", "sharp") else "rounded",
        "layout": layout if layout in ("list", "cards") else "cards",
    }
    if t == "collection":
        spec["collection"] = _norm_collection(raw.get("collection"), lang)
    else:
        spec["pages"] = _norm_pages(raw.get("pages"), lang)
    return spec


def color_emoji(h):
    r, g, b = int(h[1:3], 16), int(h[3:5], 16), int(h[5:7], 16)
    mx, mn = max(r, g, b), min(r, g, b)
    if mx < 60:
        return "⬛"
    if mn > 200 or mx - mn < 30:
        return "⬜" if mx > 150 else "⬛"
    hue = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)[0] * 360
    for limit, e in ((20, "🟥"), (45, "🟧"), (70, "🟨"), (170, "🟩"), (260, "🟦"), (340, "🟪")):
        if hue < limit:
            return e
    return "🟥"


TYPE_AR = {"text": "نص", "note": "ملاحظة", "number": "رقم", "date": "تاريخ",
           "checkbox": "إنجاز", "choice": "اختيار"}


def describe_spec(s):
    p, a = s["primary_color"], s["accent_color"]
    mode = {"light": "فاتح", "dark": "داكن", "system": "حسب الجهاز"}[s["theme_mode"]]
    corner = "مستديرة" if s["corner_style"] == "rounded" else "حادة"
    layout = "بطاقات" if s["layout"] == "cards" else "قائمة"
    kind = "إدارة قائمة عناصر" if s["template"] == "collection" else "عرض معلومات متعدد الصفحات"
    L = [f"📱 **{s['app_name']}**" + (f" — {s['tagline']}" if s["tagline"] else ""),
         f"النوع: {kind} · لغة الواجهة: {'العربية' if s['language'] == 'ar' else 'English'}", "",
         "🎨 **التصميم**",
         f"• الرئيسي {color_emoji(p)} {p} · الثانوي {color_emoji(a)} {a}",
         f"• الوضع: {mode} · الحواف: {corner}" + (f" · العرض: {layout}" if s["template"] == "collection" else ""),
         ""]
    if s["template"] == "collection":
        c = s["collection"]
        L.append("⚙️ **الوظائف**")
        L.append(f"• إضافة وتعديل وحذف {c['item_plural']}")
        L.append("• الحقول: " + "، ".join(
            f"{f['label']} ({TYPE_AR[f['type']]}" + (": " + "/".join(f["options"]) if f["type"] == "choice" else "") + ")"
            for f in c["fields"]))
        if c["categories"]:
            L.append("• التصنيفات: " + "، ".join(c["categories"]))
        if c["enable_search"]:
            L.append("• بحث سريع")
        if c["show_stats"]:
            stats = ["العدد"]
            if any(f["type"] == "number" for f in c["fields"]):
                stats.append("مجموع الأرقام" + (f" ({c['number_unit']})" if c["number_unit"] else ""))
            if any(f["type"] == "checkbox" for f in c["fields"]):
                stats.append("المنجز")
            L.append("• إحصائيات: " + "، ".join(stats))
        L.append("• تُحفظ البيانات على الجهاز ويعمل بدون إنترنت")
    else:
        L.append("📄 **الصفحات**")
        for pg in s["pages"]:
            L.append(f"• {pg['title']} ({len(pg['blocks'])} عنصر)")
        L.append("• شريط تنقل سفلي بين الصفحات، ويعمل بدون إنترنت")
    return "\n".join(L)


def _obj(props, required=None):
    d = {"type": "object", "properties": props}
    if required:
        d["required"] = required
    return d


_str = {"type": "string"}
SCHEMA = _obj({
    "template": {"type": "string", "enum": list(TEMPLATES)},
    "app_name": _str, "tagline": _str,
    "language": {"type": "string", "enum": ["ar", "en"]},
    "primary_color": _str, "accent_color": _str,
    "theme_mode": {"type": "string", "enum": ["light", "dark", "system"]},
    "corner_style": {"type": "string", "enum": ["rounded", "sharp"]},
    "layout": {"type": "string", "enum": ["list", "cards"]},
    "collection": _obj({
        "item_singular": _str, "item_plural": _str,
        "fields": {"type": "array", "items": _obj({
            "label": _str,
            "type": {"type": "string", "enum": list(FIELD_TYPES)},
            "options": {"type": "array", "items": _str}}, ["label", "type"])},
        "categories": {"type": "array", "items": _str},
        "number_unit": _str,
        "show_stats": {"type": "boolean"}, "enable_search": {"type": "boolean"},
    }, ["item_singular", "item_plural", "fields"]),
    "pages": {"type": "array", "items": _obj({
        "title": _str,
        "icon": {"type": "string", "enum": list(ICONS)},
        "blocks": {"type": "array", "items": _obj({
            "type": {"type": "string", "enum": list(BLOCKS)},
            "title": _str, "text": _str,
            "icon": {"type": "string", "enum": list(ICONS)},
            "items": {"type": "array", "items": _str}}, ["type"])}}, ["title", "blocks"])},
}, ["template", "app_name", "language", "primary_color", "accent_color"])


def extract_json(text):
    text = (text or "").strip()
    try:
        return json.loads(text)
    except ValueError:
        pass
    m = re.search(r"\{.*\}", text, flags=re.S)
    if m:
        try:
            return json.loads(m.group(0))
        except ValueError:
            return None
    return None
