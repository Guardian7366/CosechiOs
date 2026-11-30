#!/usr/bin/env python3
"""Verifica los catálogos de assets sin necesidad de Xcode.

1. Todo Contents.json de Assets.xcassets es JSON válido y cada "filename" existe.
2. Cada nombre de imagen usado en el código (AssetName.*, Image("..."),
   UIImage(named: "..."), imageName: "...") existe como .imageset.
3. Cada imageset tiene al menos una imagen y los iconos de pestaña son template.
Avisa (sin fallar) de imagesets que nadie usa.
"""
import json, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "CosechiOs"
CAT = SRC / "Assets.xcassets"
errors, warnings = [], []

# 1. Catálogo
imagesets = {}
for cj in sorted(CAT.rglob("Contents.json")):
    try:
        data = json.loads(cj.read_text(encoding="utf-8"))
    except json.JSONDecodeError as e:
        errors.append(f"{cj.relative_to(ROOT)}: JSON inválido ({e})")
        continue
    for img in data.get("images", []):
        fn = img.get("filename")
        if fn and not (cj.parent / fn).is_file():
            errors.append(f"{cj.relative_to(ROOT)}: falta el archivo '{fn}'")
    if cj.parent.suffix == ".imageset":
        files = [i["filename"] for i in data.get("images", []) if i.get("filename")]
        if not files:
            errors.append(f"{cj.parent.name}: imageset sin imágenes")
        imagesets[cj.parent.stem] = data
    # Archivos sueltos que ningún Contents.json referencia
    referenced = {i.get("filename") for i in data.get("images", [])}
    for f in cj.parent.glob("*.png"):
        if f.name not in referenced:
            warnings.append(f"{f.relative_to(ROOT)}: PNG no referenciado en Contents.json")

for name, data in imagesets.items():
    if name.startswith("tab_") and data.get("properties", {}).get("template-rendering-intent") != "template":
        errors.append(f"{name}: los iconos de pestaña deben ser template-rendering-intent=template")

# 2. Uso en código
used = {}  # nombre -> archivo
patterns = [
    re.compile(r'static\s+let\s+\w+\s*=\s*"([^"]+)"'),          # AssetName.*
    re.compile(r'\bImage\(\s*"([^"]+)"\s*\)'),
    re.compile(r'UIImage\(\s*named:\s*"([^"]+)"'),
    re.compile(r'imageName:\s*"([^"]+)"'),
    re.compile(r'\bLabel\([^)]*image:\s*"([^"]+)"'),
]
for swift in sorted(SRC.rglob("*.swift")):
    text = re.sub(r'(?m)(?<!:)//.*$', '', swift.read_text(encoding="utf-8"))  # sin comentarios
    pats = patterns if swift.name == "AppAssets.swift" else patterns[1:]
    for p in pats:
        for m in p.finditer(text):
            used.setdefault(m.group(1), swift.name)
# Nombres de SF Symbols usados con Image("...") no se esperan; los de AssetName sí.
for name, where in sorted(used.items()):
    if name not in imagesets:
        errors.append(f"'{name}' (usado en {where}) no existe en Assets.xcassets")
for name in sorted(set(imagesets) - set(used)):
    warnings.append(f"imageset '{name}' no se usa en el código")

print(f"{len(imagesets)} imagesets, {len(used)} nombres usados en el código")
for w in warnings: print("AVISO:", w)
for e in errors: print("ERROR:", e)
sys.exit(1 if errors else 0)
