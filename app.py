# -*- coding: utf-8 -*-
"""
المراة الذكية (Smart Mirror) - تشتغل بالكامل على جهازك بدون أي API خارجي.

الموديلات (بتنزل تلقائياً أول مرة من Hugging Face وبعدها بتنحفظ بالكاش):
  1) mattmdjaga/segformer_b2_clothes  -> تقسيم الجسم والملابس (وجه، شعر، قميص، بنطال، حذاء...)
  2) openai/clip-vit-base-patch32     -> Zero-shot: الشعر مرتب؟ نوع الحذاء؟ ستايل اللبس؟

التشغيل:
  pip install -r requirements.txt
  python app.py
  ثم افتح  http://127.0.0.1:7860
"""
import colorsys
import math

import cv2
import numpy as np
from PIL import Image, ImageOps
from sklearn.cluster import KMeans

import gradio as gr
import torch
from transformers import (
    AutoModelForSemanticSegmentation,
    CLIPModel,
    CLIPProcessor,
    SegformerImageProcessor,
)

SEG_ID = "mattmdjaga/segformer_b2_clothes"
CLIP_ID = "openai/clip-vit-base-patch32"
DEVICE = "cuda" if torch.cuda.is_available() else "cpu"

# ----------------------------------------------------------------------------
# تحميل الموديلات
# ----------------------------------------------------------------------------
seg_processor = seg_model = clip_model = clip_processor = None

# القيم الافتراضية للـ labels (بتتحدّث من إعدادات الموديل بعد التحميل)
ID2LABEL = {
    0: "Background", 1: "Hat", 2: "Hair", 3: "Sunglasses", 4: "Upper-clothes",
    5: "Skirt", 6: "Pants", 7: "Dress", 8: "Belt", 9: "Left-shoe",
    10: "Right-shoe", 11: "Face", 12: "Left-leg", 13: "Right-leg",
    14: "Left-arm", 15: "Right-arm", 16: "Bag", 17: "Scarf",
}
NAME2ID = {v: k for k, v in ID2LABEL.items()}


def load_models():
    global seg_processor, seg_model, clip_model, clip_processor, ID2LABEL, NAME2ID
    print(f"[+] الجهاز: {DEVICE}")
    print("[+] تحميل موديل التقسيم (أول مرة بينزل ~100MB)...")
    seg_processor = SegformerImageProcessor.from_pretrained(SEG_ID)
    seg_model = AutoModelForSemanticSegmentation.from_pretrained(SEG_ID).to(DEVICE).eval()
    print("[+] تحميل موديل CLIP (أول مرة بينزل ~600MB)...")
    clip_model = CLIPModel.from_pretrained(CLIP_ID).to(DEVICE).eval()
    clip_processor = CLIPProcessor.from_pretrained(CLIP_ID)
    ID2LABEL = {int(k): v for k, v in seg_model.config.id2label.items()}
    NAME2ID = {v: k for k, v in ID2LABEL.items()}
    print("[+] جاهز!")


# ----------------------------------------------------------------------------
# أدوات الرؤية
# ----------------------------------------------------------------------------
def segment(img: Image.Image) -> np.ndarray:
    """بترجع خريطة labels بنفس حجم الصورة."""
    inputs = seg_processor(images=img, return_tensors="pt").to(DEVICE)
    with torch.no_grad():
        logits = seg_model(**inputs).logits
        up = torch.nn.functional.interpolate(
            logits, size=img.size[::-1], mode="bilinear", align_corners=False
        )
    return up.argmax(dim=1)[0].cpu().numpy()


def mask_of(seg: np.ndarray, *names: str) -> np.ndarray:
    ids = [NAME2ID[n] for n in names if n in NAME2ID]
    return np.isin(seg, ids)


def erode(mask: np.ndarray, size=5, iters=2) -> np.ndarray:
    return cv2.erode(mask.astype(np.uint8), np.ones((size, size), np.uint8), iterations=iters).astype(bool)


def crop_bbox(img: Image.Image, mask: np.ndarray, pad=0.15):
    ys, xs = np.where(mask)
    if len(ys) == 0:
        return None
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    ph, pw = int((y1 - y0) * pad), int((x1 - x0) * pad)
    box = (max(0, x0 - pw), max(0, y0 - ph), min(img.width, x1 + pw), min(img.height, y1 + ph))
    return img.crop(box)


def clip_probs(img: Image.Image, texts):
    inputs = clip_processor(text=texts, images=img, return_tensors="pt", padding=True).to(DEVICE)
    with torch.no_grad():
        out = clip_model(**inputs)
    return out.logits_per_image.softmax(dim=-1)[0].cpu().numpy()


# ----------------------------------------------------------------------------
# الألوان
# ----------------------------------------------------------------------------
def rgb_to_lab(c):
    arr = np.array([[c]], dtype=np.float32) / 255.0
    return cv2.cvtColor(arr, cv2.COLOR_RGB2LAB)[0, 0]


PALETTE = [
    ("أسود", (20, 20, 20)), ("أبيض", (245, 245, 245)), ("رمادي فاتح", (200, 200, 200)),
    ("رمادي", (128, 128, 128)), ("رمادي غامق", (70, 70, 70)), ("كحلي", (25, 35, 80)),
    ("أزرق", (40, 90, 200)), ("أزرق سماوي", (110, 170, 230)), ("جينز", (70, 100, 150)),
    ("تركوازي", (0, 160, 170)), ("أخضر", (40, 150, 70)), ("أخضر زيتي", (100, 110, 40)),
    ("أخضر غامق", (20, 80, 45)), ("أخضر نعناعي", (160, 220, 180)), ("أصفر", (240, 215, 50)),
    ("خردلي", (200, 160, 30)), ("برتقالي", (240, 130, 30)), ("أحمر", (210, 30, 40)),
    ("عنابي", (110, 20, 45)), ("وردي", (240, 150, 180)), ("فوشيا", (220, 40, 140)),
    ("وردي باهت", (245, 205, 205)), ("بنفسجي", (110, 50, 160)), ("لافندر", (190, 170, 225)),
    ("بني", (110, 70, 40)), ("جملي", (190, 140, 90)), ("بيج", (225, 205, 170)),
    ("كريمي", (250, 240, 215)), ("كاكي", (170, 160, 110)), ("طوبي", (170, 80, 50)),
]
PALETTE_NAMES = [n for n, _ in PALETTE]
PALETTE_LAB = [rgb_to_lab(c) for _, c in PALETTE]
NEUTRALS = {"أسود", "أبيض", "رمادي فاتح", "رمادي", "رمادي غامق", "كحلي",
            "بيج", "كريمي", "كاكي", "جينز", "بني", "جملي"}


def dominant_color(rgb: np.ndarray, mask: np.ndarray, k=3):
    if mask.sum() < 300:
        return None
    m = erode(mask)
    if m.sum() < 300:
        m = mask
    px = rgb[m].astype(np.float32)
    if len(px) > 4000:
        px = px[np.random.default_rng(0).choice(len(px), 4000, replace=False)]
    km = KMeans(n_clusters=k, n_init=3, random_state=0).fit(px)
    counts = np.bincount(km.labels_)
    return tuple(int(x) for x in km.cluster_centers_[counts.argmax()])


def describe_color(rgb):
    lab = rgb_to_lab(rgb)
    name = PALETTE_NAMES[int(np.argmin([np.linalg.norm(lab - l) for l in PALETTE_LAB]))]
    h, s, v = colorsys.rgb_to_hsv(rgb[0] / 255, rgb[1] / 255, rgb[2] / 255)
    return {
        "rgb": rgb, "lab": lab, "name": name, "hex": "#%02x%02x%02x" % tuple(rgb),
        "hue": h * 360, "sat": s, "val": v, "neutral": name in NEUTRALS or s < 0.12,
    }


# ----------------------------------------------------------------------------
# لون البشرة
# ----------------------------------------------------------------------------
def analyze_skin(rgb: np.ndarray, face: np.ndarray):
    m = erode(face, 7, 3)
    if m.sum() < 300:
        m = face
    if m.sum() < 300:
        return None
    px = rgb[m].astype(np.float32).reshape(-1, 1, 3) / 255.0
    lab = cv2.cvtColor(px, cv2.COLOR_RGB2LAB).reshape(-1, 3)
    lo, hi = np.percentile(lab[:, 0], [25, 85])  # نتجاهل الظلال والعيون والشفايف
    lab = lab[(lab[:, 0] >= lo) & (lab[:, 0] <= hi)]
    if len(lab) == 0:
        return None
    L, a, b = np.median(lab, axis=0)
    if not np.isfinite([L, a, b]).all():
        return None

    ita = math.degrees(math.atan2(L - 50, b))
    if ita > 55:
        tone = "فاتح جداً"
    elif ita > 41:
        tone = "فاتح"
    elif ita > 28:
        tone = "حنطي فاتح"
    elif ita > 10:
        tone = "قمحي"
    elif ita > -30:
        tone = "أسمر"
    else:
        tone = "غامق"

    hue = math.degrees(math.atan2(b, a))
    if hue >= 57:
        undertone = "دافئ"
    elif hue <= 50:
        undertone = "بارد"
    else:
        undertone = "محايد"

    rgb_c = cv2.cvtColor(np.array([[[L, a, b]]], dtype=np.float32), cv2.COLOR_LAB2RGB)[0, 0]
    rgb_c = tuple(int(np.clip(x * 255, 0, 255)) for x in rgb_c)
    return {"tone": tone, "undertone": undertone, "hex": "#%02x%02x%02x" % rgb_c}


PALETTE_BY_UNDERTONE = {
    "دافئ": ["كريمي", "جملي", "أخضر زيتي", "طوبي", "خردلي", "أخضر غامق", "بني"],
    "بارد": ["كحلي", "عنابي", "أزرق", "بنفسجي", "رمادي", "وردي", "أخضر غامق"],
    "محايد": ["أغلب الألوان بتناسبك، جرّب الكحلي والأخضر الغامق والعنابي والبيج"],
}


# ----------------------------------------------------------------------------
# تناسق الألوان (نظرية الألوان - بدون AI)
# ----------------------------------------------------------------------------
def hue_diff(a, b):
    d = abs(a["hue"] - b["hue"]) % 360
    return min(d, 360 - d)


def evaluate_harmony(colors: dict):
    score, notes = 100, []  # notes: (ok, text, fix)
    strong = {k: v for k, v in colors.items()
              if not v["neutral"] and v["sat"] >= 0.35 and v["val"] >= 0.25}
    n = len(strong)

    if n >= 3:
        score -= 30
        names = "، ".join(v["name"] for v in strong.values())
        notes.append((False, f"فيه {n} ألوان قوية بنفس الوقت ({names})",
                      "خلّي لون قوي واحد بس، وباقي القطع بألوان هادئة (أسود/أبيض/رمادي/كحلي/بيج)"))
    elif n == 2:
        a, b = list(strong.values())
        d = hue_diff(a, b)
        if d <= 40:
            notes.append((True, f"{a['name']} و{b['name']} من نفس العائلة اللونية: متناسقين", None))
        elif 150 <= d <= 210:
            score -= 5
            notes.append((True, f"{a['name']} و{b['name']} ألوان متقابلة: مقبولة إذا واحد منهم أساسي والثاني بسيط", None))
        else:
            score -= 20
            notes.append((False, f"{a['name']} مع {b['name']} مو متناسقين",
                          "بدّل وحدة من القطعتين بلون حيادي"))
    elif n == 1:
        notes.append((True, "لون بارز واحد مع ألوان هادئة: توازن ممتاز", None))
    else:
        notes.append((True, "ألوان هادئة ومتوازنة", None))

    upper = colors.get("top") or colors.get("dress")
    bottom = colors.get("bottom")
    if upper and bottom:
        dE = float(np.linalg.norm(upper["lab"] - bottom["lab"]))
        if dE < 12:
            if upper["neutral"]:
                notes.append((True, "لبس بلون واحد تقريباً (Monochrome): أنيق إذا اختلفت الخامات", None))
            else:
                score -= 10
                notes.append((False, "لون الأعلى والأسفل متطابقين تقريباً",
                              "كسّر اللون بقطعة أفتح أو أغمق (جاكيت، حزام، بنطال بلون حيادي)"))
        elif dE >= 25:
            notes.append((True, "في تباين حلو بين الأعلى والأسفل", None))

    shoes = colors.get("shoes")
    if shoes and shoes["neutral"]:
        notes.append((True, f"الحذاء ({shoes['name']}) حيادي وبيركب مع أي لبس", None))
    elif shoes and not shoes["neutral"] and n >= 2:
        score -= 5
        notes.append((False, f"الحذاء ({shoes['name']}) بيضيف لون قوي زيادة", "جرّب حذاء أسود/أبيض/بني"))

    return max(score, 0), notes


# ----------------------------------------------------------------------------
# المناسبات
# ----------------------------------------------------------------------------
STYLES = {  # key: (نص CLIP, اسم عربي)
    "formal": ("a person wearing formal business attire, suit or elegant dress shirt", "رسمي"),
    "smart": ("a person wearing smart casual clothes, neat and stylish", "نص رسمي (Smart Casual)"),
    "casual": ("a person wearing casual everyday clothes like t-shirt and jeans", "كاجوال"),
    "sport": ("a person wearing sportswear or gym clothes", "رياضي"),
}
SHOES = {
    "sneakers": ("a photo of sneakers", "سنيكرز/رياضي"),
    "formal": ("a photo of formal leather dress shoes", "حذاء رسمي"),
    "sandals": ("a photo of sandals or flip-flops", "صندل/شبشب"),
    "boots": ("a photo of boots", "بوط"),
    "heels": ("a photo of high heels", "كعب عالي"),
    "flats": ("a photo of flat ballet shoes or loafers", "حذاء مسطح/لوفر"),
}
OCCASIONS = {
    "الجامعة": {
        "fit": {"formal": 0.6, "smart": 1.0, "casual": 0.9, "sport": 0.3},
        "shoes_ok": {"sneakers", "flats", "boots", "formal"},
        "ideas": ["كاجوال مرتب: قميص/تيشرت نظيف + جينز أو بنطال قماش + سنيكرز نظيف",
                  "طبقة خفيفة (جاكيت/كارديجان) بلون حيادي بتعطي مظهر مرتب"],
    },
    "اجتماع / شغل": {
        "fit": {"formal": 1.0, "smart": 0.9, "casual": 0.3, "sport": 0.0},
        "shoes_ok": {"formal", "flats", "heels"},
        "ideas": ["قميص/بلوزة بلون هادئ (أبيض، سماوي، بيج) + بنطال قماش (كحلي/رمادي/أسود)",
                  "جاكيت أو بليزر بيرفع الرسمية، وحذاء جلد نظيف ومصقول"],
    },
    "مع الرفقات": {
        "fit": {"formal": 0.3, "smart": 0.8, "casual": 1.0, "sport": 0.7},
        "shoes_ok": {"sneakers", "boots", "flats", "formal", "sandals"},
        "ideas": ["تيشرت/هودي مريح + جينز + سنيكرز", "جرّب لون بارز واحد وخلي الباقي هادئ"],
    },
    "مع الخطيبة / موعد": {
        "fit": {"formal": 0.7, "smart": 1.0, "casual": 0.6, "sport": 0.1},
        "shoes_ok": {"formal", "boots", "flats", "heels", "sneakers"},
        "ideas": ["Smart Casual: قميص/بلوزة بلون يناسب بشرتك + جينز غامق أو بنطال قماش",
                  "حذاء نظيف ومرتب، وانتبه للتفاصيل: شعر مرتب وعطر خفيف"],
    },
    "مناسبة رسمية (عرس/حفلة)": {
        "fit": {"formal": 1.0, "smart": 0.7, "casual": 0.1, "sport": 0.0},
        "shoes_ok": {"formal", "heels", "flats"},
        "ideas": ["بدلة أو لبس أنيق بألوان غامقة (كحلي، أسود، عنابي) مع حذاء رسمي",
                  "إكسسوار بسيط (ساعة/ربطة عنق/إيشارب أنيق) بيكمّل المظهر"],
    },
    "رياضة": {
        "fit": {"formal": 0.0, "smart": 0.2, "casual": 0.6, "sport": 1.0},
        "shoes_ok": {"sneakers"},
        "ideas": ["لبس رياضي مريح من خامات تتنفس + سنيكرز رياضي"],
    },
}


# ----------------------------------------------------------------------------
# التحليل الرئيسي
# ----------------------------------------------------------------------------
_PALETTE_RNG = np.random.default_rng(3)
SEG_COLORS = _PALETTE_RNG.integers(40, 255, size=(64, 3))


def overlay(img: Image.Image, seg: np.ndarray) -> Image.Image:
    base = np.array(img).astype(np.float32)
    col = SEG_COLORS[seg % len(SEG_COLORS)].astype(np.float32)
    alpha = np.where(seg[..., None] == 0, 0.0, 0.5)
    return Image.fromarray((base * (1 - alpha) + col * alpha).astype(np.uint8))


def swatch(hex_code, name):
    return (f'<span style="display:inline-block;width:18px;height:18px;border-radius:4px;'
            f'background:{hex_code};border:1px solid #888;vertical-align:middle;margin-left:6px"></span>{name}')


def _to_pil(image) -> Image.Image:
    if isinstance(image, Image.Image):
        img = image
    elif isinstance(image, np.ndarray):
        img = Image.fromarray(image)
    elif isinstance(image, str):
        img = Image.open(image)
    else:
        raise TypeError("الصورة وصلت بصيغة ما بنقدر نقرأها")
    return ImageOps.exif_transpose(img).convert("RGB")


def run_analysis(image, occasion, hijab_opt):
    """التحليل الكامل. بترجع dict فيه كل النتائج (بيستعملها الموقع وتطبيق الموبايل)."""
    img = _to_pil(image)
    img.thumbnail((1024, 1024))
    rgb = np.array(img)
    seg = segment(img)
    occ = OCCASIONS[occasion]

    face = mask_of(seg, "Face")
    hair = mask_of(seg, "Hair")
    cover_raw = mask_of(seg, "Scarf", "Hat")
    face_area = max(int(face.sum()), 1)

    # --- الحجاب ---
    if hijab_opt == "نعم":
        covered, cover = True, cover_raw | hair
    elif hijab_opt == "لا":
        covered, cover = False, cover_raw
    else:
        covered = cover_raw.sum() > 0.4 * face_area and hair.sum() < 0.6 * face_area
        cover = cover_raw

    # --- ألوان القطع ---
    parts = {
        "top": ("القميص / التيشرت", mask_of(seg, "Upper-clothes")),
        "dress": ("الفستان", mask_of(seg, "Dress")),
        "bottom": ("البنطال / التنورة", mask_of(seg, "Pants", "Skirt")),
        "shoes": ("الحذاء", mask_of(seg, "Left-shoe", "Right-shoe")),
    }
    if covered:
        parts["head"] = ("الحجاب", cover)

    colors, labels = {}, {}
    for key, (label, m) in parts.items():
        c = dominant_color(rgb, m)
        if c:
            colors[key] = describe_color(c)
            labels[key] = label

    # --- البشرة ---
    skin = analyze_skin(rgb, face)

    # --- الشعر ---
    hair_text, hair_neat = None, None
    if covered:
        hair_text = "مغطى بالحجاب"
    elif hair.sum() > 300:
        head = crop_bbox(img, hair | face)
        p = clip_probs(head, [
            "a photo of a person with neat, well-groomed, combed hair",
            "a photo of a person with messy, unkempt, disheveled hair",
        ])
        hair_neat = bool(p[0] >= 0.5)
        hair_text = f"{'مرتب ✅' if hair_neat else 'غير مرتب ⚠️'} (ثقة تقريبية {max(p) * 100:.0f}%)"
    else:
        hair_text = "مو ظاهر بالصورة"

    # --- نوع الحذاء ---
    shoe_key, shoe_ok = None, None
    shoe_probs = []
    for nm in ("Left-shoe", "Right-shoe"):
        m = mask_of(seg, nm)
        if m.sum() > 200:
            crop = crop_bbox(img, m, pad=0.2)
            shoe_probs.append(clip_probs(crop, [v[0] for v in SHOES.values()]))
    if shoe_probs:
        avg = np.mean(shoe_probs, axis=0)
        shoe_key = list(SHOES.keys())[int(np.argmax(avg))]
        shoe_ok = shoe_key in occ["shoes_ok"]

    # --- ستايل اللبس ---
    sp = clip_probs(img, [v[0] for v in STYLES.values()])
    style_keys = list(STYLES.keys())
    best_style = style_keys[int(np.argmax(sp))]
    fit = float(sum(p * occ["fit"][k] for p, k in zip(sp, style_keys)))

    # --- التناسق ---
    harmony, notes = evaluate_harmony(colors)

    # --- النتيجة النهائية ---
    shoe_score = 0.7 if shoe_ok is None else (1.0 if shoe_ok else 0.3)
    total = 0.5 * harmony + 35 * fit + 15 * shoe_score
    if hair_neat is False:
        total -= 5
    total = int(max(0, min(100, round(total))))
    verdict = ("ممتاز 🔥" if total >= 85 else "كتير منيح 👌" if total >= 70
               else "مقبول مع شوية تعديلات 🙂" if total >= 55 else "بدو تغيير 🔄")

    # --- الاقتراحات ---
    tips = []
    if fit < 0.6:
        tips.append(f"لبسك الحالي أقرب لستايل «{STYLES[best_style][1]}» وهاي المناسبة بتحتاج ستايل أرسمي/أنسب.")
    for ok, text, fix in notes:
        if not ok and fix:
            tips.append(fix)
    if shoe_ok is False:
        okn = "، ".join(SHOES[k][1] for k in occ["shoes_ok"])
        tips.append(f"الحذاء ({SHOES[shoe_key][1]}) مو أنسب خيار للمناسبة، جرّب: {okn}")
    if hair_neat is False:
        tips.append("رتّب شعرك شوي (سيروم/مشط) قبل ما تطلع.")
    if covered and "head" in colors:
        tips.append("لون الحجاب بيكون أحلى إذا كان حيادي أو من نفس عائلة لون القميص.")
    for idea in occ["ideas"]:
        tips.append("فكرة: " + idea)
    if skin:
        pal = PALETTE_BY_UNDERTONE[skin["undertone"]]
        tips.append("ألوان بتناسب درجة بشرتك: " + "، ".join(pal))
    missing = [lbl for k, lbl in (("bottom", "البنطال"), ("shoes", "الحذاء")) if k not in colors and "dress" not in colors]
    if missing:
        tips.append("ما ظهر بالصورة: " + "، ".join(missing) + " — وقّف بحيث يبين جسمك كامل.")

    level = ("excellent" if total >= 85 else "very_good" if total >= 70
             else "ok" if total >= 55 else "change")
    return {
        "occasion": occasion,
        "total": total,
        "verdict": verdict,
        "level": level,
        "harmony": harmony,
        "skin": skin,
        "parts": [{"key": k, "label": labels[k], "name": c["name"], "hex": c["hex"]} for k, c in colors.items()],
        "hair": {"text": hair_text, "neat": hair_neat, "covered": bool(covered)},
        "shoe": None if shoe_key is None else {"key": shoe_key, "label": SHOES[shoe_key][1], "ok": bool(shoe_ok)},
        "style": {
            "key": best_style,
            "label": STYLES[best_style][1],
            "fit": round(fit, 3),
            "probs": [{"key": k, "label": STYLES[k][1], "p": round(float(p), 3)} for k, p in zip(style_keys, sp)],
        },
        "notes": [{"ok": bool(ok), "text": t} for ok, t, _ in notes],
        "tips": tips,
        "missing": missing,
        "overlay": overlay(img, seg),
    }


def analyze(image, occasion, hijab_opt):
    if image is None:
        gr.Warning("ما في صورة. افتح الكاميرا ووقّف قدامها، أو ارفع صورة، وبعدين اضغط حلّل.")
        yield (
            None,
            "<div dir='rtl' style='font-size:18px'>⚠️ ما في صورة. افتح الكاميرا ووقّف قدامها، أو ارفع صورة، وبعدين اضغط «حلّل».</div>",
        )
        return

    yield None, "<div dir='rtl' style='font-size:18px'>جاري التحليل... لا تقفل الصفحة.</div>"
    r = run_analysis(image, occasion, hijab_opt)

    # --- HTML ---
    rows = [f"<li><b>{p['label']}:</b> {swatch(p['hex'], p['name'])}</li>" for p in r["parts"]]
    skin = r["skin"]
    if skin:
        rows.insert(0, f"<li><b>لون البشرة:</b> {swatch(skin['hex'], skin['tone'])} — تحت اللون: {skin['undertone']}</li>")
    rows.append(f"<li><b>الشعر:</b> {r['hair']['text']}</li>")
    if r["shoe"]:
        rows.append(f"<li><b>نوع الحذاء:</b> {r['shoe']['label']}</li>")
    rows.append(f"<li><b>ستايل اللبس:</b> {r['style']['label']}</li>")

    harmony_html = "".join(f"<li>{'✅' if n['ok'] else '❌'} {n['text']}</li>" for n in r["notes"])
    tips_html = "".join(f"<li>{t}</li>" for t in r["tips"])

    html = f"""
    <div dir="rtl" style="text-align:right;line-height:1.9;font-size:16px">
      <h2>النتيجة: {r['total']}/100 — {r['verdict']}</h2>
      <p>المناسبة: <b>{occasion}</b> | تناسق الألوان: <b>{r['harmony']}/100</b></p>
      <h3>🔍 اللي شافه النظام</h3><ul>{''.join(rows)}</ul>
      <h3>🎨 تناسق الألوان</h3><ul>{harmony_html}</ul>
      <h3>💡 اقتراحات</h3><ul>{tips_html}</ul>
      <p style="opacity:.7;font-size:13px">ملاحظة: النتائج تقديرية وبتتأثر بالإضاءة وجودة الكاميرا.
      الحجاب والشعر أصعب نقطتين على الموديلات الجاهزة؛ إذا النتيجة غلط استخدم خيار «الحجاب» يدوياً.</p>
    </div>
    """
    yield r["overlay"], html


# ----------------------------------------------------------------------------
# الواجهة
# ----------------------------------------------------------------------------
# إذا الكاميرا مفتوحة ولسّا ما في صورة محفوظة، خذ اللقطة الحالية قبل التحليل.
_CAPTURE_JS = """
async (image, occasion, hijab) => {
  const video = document.querySelector("video");
  const live = video && video.videoWidth > 0 && video.readyState >= 2
    && video.offsetParent !== null;
  const empty = image == null || (image.path == null && (image.url == null || image.url === ""));
  if (live && empty) {
    const canvas = document.createElement("canvas");
    canvas.width = video.videoWidth;
    canvas.height = video.videoHeight;
    canvas.getContext("2d").drawImage(video, 0, 0);
    image = {
      url: canvas.toDataURL("image/jpeg", 0.92),
      orig_name: "mirror.jpg",
      mime_type: "image/jpeg",
      meta: {_type: "gradio.FileData"}
    };
  }
  return [image, occasion, hijab];
}
"""


def build_ui():
    with gr.Blocks(title="المراة الذكية") as demo:
        gr.Markdown(
            "# 🪞 المراة الذكية\n"
            "ارفع صورة بجسمك كامل، أو افتح الكاميرا ووقّف قدامها، وبعدين اضغط «حلّل».\n"
            "إذا الكاميرا مفتوحة، الزر بياخد اللقطة الحالية لحاله."
        )
        with gr.Row():
            with gr.Column():
                inp = gr.Image(
                    sources=["webcam", "upload"],
                    type="pil",
                    label="الكاميرا / رفع صورة",
                    webcam_options=gr.WebcamOptions(mirror=True),
                )
                occ = gr.Dropdown(list(OCCASIONS.keys()), value="الجامعة", label="وين رايح؟")
                hij = gr.Radio(["تلقائي", "نعم", "لا"], value="تلقائي", label="هل في حجاب؟")
                btn = gr.Button("حلّل", variant="primary")
            with gr.Column():
                out_img = gr.Image(label="تقسيم الجسم والملابس")
                out_html = gr.HTML()
        btn.click(
            analyze,
            [inp, occ, hij],
            [out_img, out_html],
            js=_CAPTURE_JS,
            scroll_to_output=True,
        )
    return demo


if __name__ == "__main__":
    load_models()
    build_ui().launch()  # لمشاركة رابط مؤقت للموبايل: launch(share=True)
