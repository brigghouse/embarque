#!/usr/bin/env python3
"""Genera el icono de Celosía: SVG, PNG 1024 sin alfa y reducciones de comprobación.
Requiere rsvg-convert (librsvg) y Pillow. Uso: python3 Diseno/Icono/generar_icono.py"""
import os, subprocess
from PIL import Image
AQUI = os.path.dirname(os.path.abspath(__file__))

FONDO   = "#1D5B47"   # persiana
SOMBRA  = "#0C2A21"   # lo que hay detrás de la celosía
PAPEL   = "#FAF6EC"   # papel térmico
LUZ     = "#F2B33D"   # el dato que aún se ve

# Resguardo: 800 x 560 centrado, radio 44, muescas de perforado de radio 58 a media altura
X0, Y0, AN, AL, R, RM = 112, 246, 800, 532, 48, 60
X1, Y1, CY = X0 + AN, Y0 + AL, 512
silueta = (f"M{X0+R},{Y0} H{X1-R} A{R},{R} 0 0 1 {X1},{Y0+R} V{CY-RM} "
           f"A{RM},{RM} 0 0 0 {X1},{CY+RM} V{Y1-R} A{R},{R} 0 0 1 {X1-R},{Y1} H{X0+R} "
           f"A{R},{R} 0 0 1 {X0},{Y1-R} V{CY+RM} A{RM},{RM} 0 0 0 {X0},{CY-RM} V{Y0+R} "
           f"A{R},{R} 0 0 1 {X0+R},{Y0} Z")

PASO, GROSOR, MARCO = 266, 56, 44   # paso entre listones (en x+y), grosor del listón, marco
listones = []
for k in range(-6, 7):
    c = (k + 0.5) * PASO
    # x + y = 1024 + c  (diagonal descendente hacia la izquierda)
    listones.append(f'<line x1="{1024+c+600}" y1="-600" x2="{c-600}" y2="{1024+600}"/>')
    # x - y = c
    listones.append(f'<line x1="{c-600}" y1="-600" x2="{1024+c+600}" y2="{1024+600}"/>')

d = PASO / 2
rombo = f"M512,{512-d} L{512+d},512 L512,{512+d} L{512-d},512 Z"

svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">
  <title>Celosía</title>
  <defs><clipPath id="resguardo"><path d="{silueta}"/></clipPath></defs>
  <rect width="1024" height="1024" fill="{FONDO}"/>
  <g clip-path="url(#resguardo)">
    <rect width="1024" height="1024" fill="{SOMBRA}"/>
    <path d="{rombo}" fill="{LUZ}"/>
    <g stroke="{PAPEL}" stroke-width="{GROSOR}" stroke-linecap="butt">
      {"".join(listones)}
    </g>
  </g>
  <path d="{silueta}" fill="none" stroke="{PAPEL}" stroke-width="{MARCO}" stroke-linejoin="round"/>
</svg>
'''
ruta_svg = os.path.join(AQUI, "celosia-icono.svg")
open(ruta_svg, "w", encoding="utf-8").write(svg)
tmp = os.path.join(AQUI, "_tmp.png")
subprocess.run(["rsvg-convert", "-w", "1024", "-h", "1024", ruta_svg, "-o", tmp], check=True)
im = Image.open(tmp).convert("RGBA")
plano = Image.new("RGB", im.size, FONDO); plano.paste(im, mask=im.split()[3])
plano.save(os.path.join(AQUI, "celosia-icono-1024.png"))
os.remove(tmp)
for lado in (180, 120, 60):
    plano.resize((lado, lado), Image.LANCZOS).save(os.path.join(AQUI, f"comprobacion-{lado}.png"))
# Hoja de comprobación: 60 px sobre claro y oscuro, con la máscara aproximada de iOS
def con_mascara(img, lado, fondo):
    from PIL import ImageDraw
    g = 4; a = img.resize((lado*g, lado*g), Image.LANCZOS)
    m = Image.new("L", a.size, 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, lado*g-1, lado*g-1], radius=int(lado*g*0.2237), fill=255)
    base = Image.new("RGB", a.size, fondo); base.paste(a, mask=m); return base.resize((lado, lado), Image.LANCZOS)
hoja = Image.new("RGB", (520, 260), "#FFFFFF"); hoja.paste(Image.new("RGB", (260, 260), "#000000"), (260, 0))
for i, fondo in enumerate(("#FFFFFF", "#000000")):
    hoja.paste(con_mascara(plano, 60, fondo), (20 + 260*i, 20))
    hoja.paste(con_mascara(plano, 120, fondo), (100 + 260*i, 20))
    hoja.paste(con_mascara(plano, 40, fondo), (20 + 260*i, 100))
    hoja.paste(con_mascara(plano, 29, fondo), (20 + 260*i, 160))
hoja = hoja.resize((1040, 520), Image.NEAREST)
hoja.save(os.path.join(AQUI, "comprobacion-hoja.png"))
p = Image.open(os.path.join(AQUI, "celosia-icono-1024.png"))
print(p.size, p.mode)
