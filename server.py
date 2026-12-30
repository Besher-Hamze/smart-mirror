# -*- coding: utf-8 -*-
"""
خادم تطبيق LookWise (Flutter).
بيستعمل نفس التحليل الموجود بـ app.py وبيرجّع النتيجة كـ JSON.

التشغيل:
  pip install -r requirements.txt
  python server.py
بعدها بالتطبيق: الإعدادات ← عنوان السيرفر ← حط العنوان اللي بيطبعه السيرفر (مثلاً http://192.168.1.5:8000)
الموبايل والكمبيوتر لازم يكونوا على نفس شبكة الواي فاي.
"""
import base64
import io
import socket
import sys

# على ويندوز الطباعة بالعربي بتوقف السيرفر إذا الخرج مو UTF-8
for _s in (sys.stdout, sys.stderr):
    if hasattr(_s, "reconfigure"):
        _s.reconfigure(encoding="utf-8", errors="replace")

import uvicorn
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from PIL import Image, UnidentifiedImageError

import app as mirror

api = FastAPI(title="LookWise API")
api.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])

HIJAB = {"auto": "تلقائي", "yes": "نعم", "no": "لا"}
OCCASION_ICONS = {
    "الجامعة": "school",
    "اجتماع / عمل": "work",
    "مع الأصدقاء": "friends",
    "موعد": "date",
    "مناسبة رسمية (عرس/حفلة)": "formal",
    "رياضة": "sport",
}


@api.get("/health")
def health():
    return {"ok": True, "device": mirror.DEVICE}


@api.get("/occasions")
def occasions():
    return [{"name": k, "icon": OCCASION_ICONS.get(k, "event")} for k in mirror.OCCASIONS]


@api.post("/analyze")
async def analyze(image: UploadFile = File(...), occasion: str = Form(...), hijab: str = Form("auto")):
    if occasion not in mirror.OCCASIONS:
        raise HTTPException(400, "المناسبة غير معروفة")
    if hijab not in HIJAB:
        raise HTTPException(400, "قيمة الحجاب يجب أن تكون auto أو yes أو no")
    try:
        img = Image.open(io.BytesIO(await image.read()))
        img.load()
    except (UnidentifiedImageError, OSError):
        raise HTTPException(400, "الملف ليس صورة صالحة")

    try:
        r = mirror.run_analysis(img, occasion, HIJAB[hijab])
    except mirror.NoPersonError as e:
        raise HTTPException(422, str(e))
    buf = io.BytesIO()
    r.pop("overlay").save(buf, format="JPEG", quality=85)
    r["overlay_jpg"] = base64.b64encode(buf.getvalue()).decode()
    return r


def local_ips():
    ips = set()
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ips.add(s.getsockname()[0])
        s.close()
    except OSError:
        pass
    try:
        ips.update(i[4][0] for i in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET))
    except OSError:
        pass
    return sorted(ip for ip in ips if not ip.startswith("127."))


if __name__ == "__main__":
    mirror.load_models()
    print("\n[+] ضع أحد هذه العناوين في إعدادات التطبيق:")
    for ip in local_ips():
        print(f"    http://{ip}:8000")
    print("    (على محاكي أندرويد: http://10.0.2.2:8000)\n")
    uvicorn.run(api, host="0.0.0.0", port=8000)
