#!/usr/bin/env python3
"""Icono de Celosía: un código de barras con una franja que lo tapa. Claro, oscuro y tintado.

Las cinco barras parten del glifo «barcode» de Lucide (licencia ISC, https://lucide.dev), con grosores
desiguales para que se lea como un código a 60 px. Necesita rsvg-convert y Pillow.

Uso: python3 Diseno/Icono/generar_icono.py
"""
import io
import json
import subprocess
from pathlib import Path

from PIL import Image

AQUI = Path(__file__).resolve().parent
CATALOGO = AQUI.parent.parent / "Celosia/Recursos/Assets.xcassets/AppIcon.appiconset"
GROSORES, HUECO = (96, 44, 124, 44, 76), 48
ARRIBA, ALTO = 242, 540
FRANJA = (140, 424, 744, 176, 46)  # x, y, ancho, alto, radio

# Nombre: fondo de arriba, fondo de abajo, barras, franja.
VARIANTES = {
    "claro": ("#13895F", "#0A6B49", "#FFFFFF", "#0A0A0A"),
    "oscuro": ("#12241C", "#08110D", "#35C98F", "#F4F6F5"),
    "tintado": ("#1C1C1C", "#0C0C0C", "#FFFFFF", "#6A6A6A"),
}


def svg(arriba: str, abajo: str, barras: str, franja: str) -> str:
    x = (1024 - sum(GROSORES) - HUECO * (len(GROSORES) - 1)) / 2
    trazos = []
    for grosor in GROSORES:
        trazos.append(f'<rect x="{x}" y="{ARRIBA}" width="{grosor}" height="{ALTO}" rx="14" fill="{barras}"/>')
        x += grosor + HUECO
    fx, fy, fw, fh, fr = FRANJA
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'
        f'<defs><linearGradient id="f" x2="0" y2="1"><stop stop-color="{arriba}"/><stop offset="1" stop-color="{abajo}"/>'
        '</linearGradient></defs><rect width="1024" height="1024" fill="url(#f)"/>' + "".join(trazos)
        + f'<rect x="{fx}" y="{fy}" width="{fw}" height="{fh}" rx="{fr}" fill="{franja}"/></svg>\n'
    )


def main() -> None:
    imagenes = []
    for viejo in CATALOGO.glob("*.png"):
        viejo.unlink()
    for nombre, colores in VARIANTES.items():
        fuente = AQUI / f"icono-{nombre}.svg"
        fuente.write_text(svg(*colores), encoding="utf-8")
        png = subprocess.run(["rsvg-convert", str(fuente)], check=True, capture_output=True).stdout
        # Sin canal alfa: la App Store lo rechaza.
        Image.open(io.BytesIO(png)).convert("RGB").save(CATALOGO / f"icono-{nombre}.png")
        entrada = {"filename": f"icono-{nombre}.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}
        if nombre != "claro":
            entrada["appearances"] = [
                {"appearance": "luminosity", "value": "dark" if nombre == "oscuro" else "tinted"}
            ]
        imagenes.append(entrada)
    (CATALOGO / "Contents.json").write_text(
        json.dumps({"images": imagenes, "info": {"author": "xcode", "version": 1}}, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
