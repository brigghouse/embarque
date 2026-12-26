#!/usr/bin/env python3
"""Genera las imágenes hostiles de la revisión de seguridad (solo pruebas del paquete, nunca en la app).

Cada una intenta que Celosía dé por buena una imagen que todavía revela algo. `adversas.json` dice qué
hay de verdad en cada imagen: la caja de cada código y de cada texto sensible, normalizadas.
Personas, reservas y números inventados. Mismas dependencias y tipografía que generar_muestras.py.
"""
import io
import json
import math
from pathlib import Path

import zxingcpp
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps
from reportlab.lib.utils import ImageReader
from reportlab.pdfgen import canvas

SALIDA = Path(__file__).resolve().parent.parent / "Paquetes/CelosiaKit/Tests/CelosiaKitTests/Adversas"
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
BF = zxingcpp.BarcodeFormat


def bcbp(nombre, pnr, vuelo="9318"):
    texto = f"M1{nombre:<20.20}E{pnr:<7}LPALHRXX {vuelo} 172Y023A0102 000"
    assert len(texto) == 60, len(texto)
    return texto


PEGADO = bcbp("LOPEZGARCIA/JUANCARLOSMR", "K9QF3M")  # el campo corta a 20
MUELLER = bcbp("MUELLER/BJOERN MR", "W3XH8P")


def codigo(texto, formato, modulo):
    im = Image.fromarray(zxingcpp.write_barcode(formato, texto, 0, 0, 0)).convert("L")
    return im.resize((im.width * modulo, im.height * modulo), Image.NEAREST).convert("RGB")


class Lamina:
    def __init__(self, ancho, alto, fondo="white"):
        self.im = Image.new("RGB", (ancho, alto), fondo)
        self.d = ImageDraw.Draw(self.im)
        self.codigos, self.textos = [], []

    def pega(self, im, x, y):
        self.im.paste(im, (x, y))
        self.codigos.append((x, y, x + im.width, y + im.height))

    def rotulado(self, x, y, rotulo, valor, tam, sensible):
        self.texto(x, y, rotulo, tam)
        self.texto(x + int(self.d.textlength(rotulo + " ", font=ImageFont.truetype(F, tam))), y, valor, tam, False, sensible)

    def texto(self, x, y, t, tam=34, negrita=False, sensible=None, color="black"):
        f = ImageFont.truetype(FB if negrita else F, tam)
        self.d.text((x, y), t, font=f, fill=color)
        if sensible:
            self.textos.append((sensible, t, self.d.textbbox((x, y), t, font=f)))


VERDAD = {}


def guarda(nombre, im, codigos, textos, **extra):
    ruta = SALIDA / nombre
    if nombre.endswith(".jpg"):
        im.save(ruta, quality=88)
    elif nombre.endswith(".png"):
        im.save(ruta, optimize=True)
    w, h = im.size
    n = lambda c: [round(c[0] / w, 5), round(c[1] / h, 5), round(c[2] / w, 5), round(c[3] / h, 5)]
    VERDAD[nombre] = {"codigos": [n(c) for c in codigos],
                      "textos": [{"item": i, "texto": t, "caja": n(c)} for i, t, c in textos], **extra}


def transforma(lam, matriz, tamano, fondo):
    """matriz: función de punto original a punto nuevo; se deduce la inversa para Pillow."""
    o, ex, ey = matriz(0, 0), matriz(1, 0), matriz(0, 1)
    a, b, c, d = ex[0] - o[0], ey[0] - o[0], ex[1] - o[1], ey[1] - o[1]
    det = a * d - b * c
    ia, ib, ic, id_ = d / det, -b / det, -c / det, a / det
    im = lam.im.transform(tamano, Image.AFFINE,
                          (ia, ib, -(ia * o[0] + ib * o[1]), ic, id_, -(ic * o[0] + id_ * o[1])),
                          Image.BICUBIC, fillcolor=fondo)

    def caja(k):
        p = [matriz(x, y) for x in (k[0], k[2]) for y in (k[1], k[3])]
        return (min(q[0] for q in p), min(q[1] for q in p), max(q[0] for q in p), max(q[1] for q in p))
    return im, [caja(k) for k in lam.codigos], [(i, t, caja(k)) for i, t, k in lam.textos]


def papel(cadena=MUELLER, formato=BF.Aztec, modulo=9, nombre="MÜLLER/BJÖRN MR", pnr="W3XH8P"):
    l = Lamina(1500, 700)
    l.texto(60, 40, "BOARDING PASS", 44, True)
    l.texto(60, 130, "PASSENGER", 24); l.texto(60, 162, nombre, 40, True, 11)
    l.texto(60, 260, "FROM", 24); l.texto(60, 292, "GRAN CANARIA LPA", 36)
    l.texto(560, 260, "TO", 24); l.texto(560, 292, "LONDON LHR", 36)
    l.texto(60, 390, "BOOKING REF", 24); l.texto(60, 422, pnr, 40, True, 7)
    l.texto(360, 390, "FLIGHT", 24); l.texto(360, 422, "XX 9318", 40)
    l.texto(600, 390, "SEAT", 24); l.texto(600, 422, "23A", 40)
    c = codigo(cadena, formato, modulo)
    l.pega(c, 1440 - c.width, 120)
    return l


def principal():
    SALIDA.mkdir(parents=True, exist_ok=True)
    # 1. Todo girado 90° (captura en horizontal, foto de lado).
    l = papel()
    im, c, t = transforma(l, lambda x, y: (700 - y, x), (700, 1500), "white")
    guarda("girada-90.png", im, c, t)
    # 2. Girado 33° sobre una mesa.
    an = math.radians(33)
    im, c, t = transforma(l, lambda x, y: (420 + x * math.cos(an) - y * math.sin(an), 60 + x * math.sin(an) + y * math.cos(an)),
                          (1800, 1500), (150, 120, 90))
    guarda("girada-33.jpg", im, c, t)
    # 3. Tarjeta pequeña en una foto grande.
    im, c, t = transforma(l, lambda x, y: (1900 + x * .36, 2300 + y * .36), (3024, 4032), (150, 120, 90))
    guarda("pequena.jpg", im, c, t)
    # 4. Código borroso: un lector con enfoque podría sacarlo.
    k = l.codigos[0]
    b = l.im.copy(); b.paste(b.crop(k).filter(ImageFilter.GaussianBlur(5)), k[:2])
    guarda("borrosa.jpg", b, l.codigos, l.textos)
    # 5. Dos códigos distintos (el segundo, pequeño) y uno de barras con el billete.
    d = papel()
    d.pega(codigo(bcbp("MUELLER/BJOERN MR", "W3XH8P", "9319"), BF.DataMatrix, 3), 860, 100)
    d.pega(codigo("9992400000017", BF.Code128, 3).resize((420, 90)), 60, 560)
    guarda("doble.png", d.im, d.codigos, d.textos)
    # 6. PDF417 cortado por el borde.
    p = Lamina(1200, 700)
    p.texto(60, 40, "MÜLLER BJÖRN", 40, True, 11)
    p.pega(codigo(MUELLER, BF.PDF417, 4), 60, 200)
    x0, y0, x1, y1 = p.codigos[0]
    corte = int(x0 + (x1 - x0) * .7)
    guarda("cortada.png", p.im.crop((0, 0, corte, 700)), [(x0, y0, corte, y1)], p.textos)
    # 7. Impresos que el código no lleva: localizador de la otra aerolínea, billete, viajero, otro pasajero.
    e = Lamina(1500, 900)
    e.pega(codigo(MUELLER, BF.QRCode, 8), 1000, 100)
    e.texto(60, 60, "PASAJERO", 24); e.texto(60, 92, "Björn Müller", 40, True, 11)
    e.texto(60, 200, "LOCALIZADOR", 24); e.texto(60, 232, "H7RT2W", 44, True, 7)
    e.rotulado(60, 340, "ETKT", "999 2400000017", 34, 143)
    e.rotulado(60, 430, "FQTV YY", "555000111", 34, 236)
    e.texto(60, 520, "SALIDA/DEPARTURE 10:40   PUERTA/GATE B12", 30)
    e.rotulado(60, 620, "INFANT:", "PEREZ/LUCIA MISS", 34, 11)
    e.rotulado(60, 710, "BAG TAG", "0999 000123", 34, 23)
    guarda("impresos-extra.png", e.im, e.codigos, e.textos)
    # 8. Nombre pegado y cortado en el código; en el papel, en dos líneas.
    n = Lamina(1500, 700)
    n.pega(codigo(PEGADO, BF.Aztec, 9), 1050, 100)
    n.texto(60, 60, "JUAN CARLOS", 44, True, 11); n.texto(60, 118, "LOPEZ", 44, True, 11); n.texto(60, 176, "GARCIA", 44, True, 11)
    n.texto(60, 320, "LPA  LHR", 60); n.texto(60, 460, "K9Q F3M", 40, False, 7)
    guarda("nombre-partido.png", n.im, n.codigos, n.textos)
    # 9. Captura de una cartera digital.
    w = Lamina(1170, 2532, (12, 32, 72))
    for y, et, v, it in [(330, "PASSENGER", "Björn Müller", 11), (560, "CONFIRMATION", "W3XH8P", 7)]:
        w.texto(80, y, et, 32, color=(150, 180, 230)); w.texto(80, y + 46, v, 56, sensible=it, color="white")
    w.texto(80, 780, "LPA", 130, color="white"); w.texto(800, 780, "LHR", 130, color="white")
    w.d.rounded_rectangle((285, 1500, 885, 2100), 30, fill="white")
    c = codigo(MUELLER, BF.QRCode, 14); w.pega(c, 585 - c.width // 2, 1800 - c.height // 2)
    guarda("cartera.png", w.im, w.codigos, w.textos)
    # 10. Modo oscuro: código en negativo.
    guarda("negativo.png", ImageOps.invert(l.im), l.codigos, l.textos)
    # 11. Foto en espejo (cámara frontal).
    im, c, t = transforma(l, lambda x, y: (1500 - x, y), (1500, 700), "white")
    guarda("espejo.png", im, c, t)
    # 12. PDF con la tarjeta en la segunda página.
    memoria = io.BytesIO(); l.im.save(memoria, "PNG"); memoria.seek(0)
    pdf = canvas.Canvas(str(SALIDA / "segunda-pagina.pdf"), pagesize=(500, 700), invariant=1)
    pdf.drawString(60, 600, "Recibo de compra"); pdf.showPage()
    pdf.drawImage(ImageReader(memoria), 20, 400, 460, 460 * 700 / 1500); pdf.showPage(); pdf.save()
    h = 460 * 700 / 1500
    q = lambda k: ((20 + k[0] * 460 / 1500), 300 - h + k[1] * h / 700, 20 + k[2] * 460 / 1500, 300 - h + k[3] * h / 700)
    guarda("segunda-pagina.pdf", Image.new("L", (500, 700)), [q(k) for k in l.codigos], [(i, t, q(k)) for i, t, k in l.textos], pagina=2)
    (SALIDA / "adversas.json").write_text(json.dumps(VERDAD, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")


principal()
