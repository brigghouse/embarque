#!/usr/bin/env python3
"""Lee tokens.json; comprueba contrastes WCAG 2.x y escribe Colores.xcassets y contraste.md.
Uso: python3 Diseno/Tokens/generar_tokens.py   (sale con código 1 si un par no llega a su mínimo)"""
import json, os, sys
AQUI = os.path.dirname(os.path.abspath(__file__))
datos = json.load(open(os.path.join(AQUI, "tokens.json"), encoding="utf-8"))
col = datos["colores"]

def rgb(h):
    h = h.lstrip("#"); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))
def lum(h):
    def c(v):
        v /= 255.0
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
    r, g, b = (c(v) for v in rgb(h)); return 0.2126*r + 0.7152*g + 0.0722*b
def razon(a, b):
    la, lb = lum(a), lum(b); la, lb = max(la, lb), min(la, lb); return (la + 0.05) / (lb + 0.05)

fallos = 0
lineas = ["| Texto o trazo | Fondo | Mínimo | Claro | Oscuro |", "|---|---|---|---|---|"]
for a, b, minimo in datos["pares"]:
    rc, ro = razon(col[a]["claro"], col[b]["claro"]), razon(col[a]["oscuro"], col[b]["oscuro"])
    if rc < minimo or ro < minimo: fallos += 1
    marca = lambda r: f"{r:.2f}" + ("" if r >= minimo else " FALLA")
    lineas.append(f"| `{a}` | `{b}` | {minimo:g} | {marca(rc)} | {marca(ro)} |")
open(os.path.join(AQUI, "contraste.md"), "w", encoding="utf-8").write("\n".join(lineas) + "\n")
print("\n".join(lineas))

raiz = os.path.join(AQUI, "Colores.xcassets")
os.makedirs(raiz, exist_ok=True)
json.dump({"info": {"author": "xcode", "version": 1}}, open(os.path.join(raiz, "Contents.json"), "w"), indent=2)
def comp(h):
    r, g, b = rgb(h)
    return {"color-space": "srgb", "components": {"red": f"0x{r:02X}", "green": f"0x{g:02X}", "blue": f"0x{b:02X}", "alpha": "1.000"}}
for nombre, v in col.items():
    d = os.path.join(raiz, f"{nombre}.colorset"); os.makedirs(d, exist_ok=True)
    cont = {"colors": [
        {"idiom": "universal", "color": comp(v["claro"])},
        {"idiom": "universal", "appearances": [{"appearance": "luminosity", "value": "dark"}], "color": comp(v["oscuro"])}],
        "info": {"author": "xcode", "version": 1}}
    with open(os.path.join(d, "Contents.json"), "w") as f:
        json.dump(cont, f, indent=2); f.write("\n")
sys.exit(1 if fallos else 0)
