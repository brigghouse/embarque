#!/usr/bin/env python3
"""Genera las tarjetas de embarque de muestra de Celosía (solo desarrollo; se ejecuta en Linux).

Salida: Celosia/Recursos/Muestras/ (códigos sueltos, tarjetas ficticias, casos de error, un PDF y
`muestras.json`, el oráculo de las pruebas). El script relee cada código que genera y falla si
la cadena no coincide.

Dependencias, con versiones fijadas para que la salida sea reproducible:
    pip install zxing-cpp==2.3.0 Pillow==13.0.0 playwright   (y Google Chrome)
    zxing-cpp: Apache-2.0. Pillow: MIT-CMU (HPND).
La maqueta de la tarjeta, sus tipografías y sus licencias están en `tarjeta_html.py`.

Personas, reservas y billetes son inventados. El diseño de la tarjeta es propio: no imita a
ninguna aerolínea y lleva la palabra MUESTRA.

Uso: python3 herramientas/generar_muestras.py
"""
from __future__ import annotations

import json
import random
import sys
import time
from pathlib import Path

import zxingcpp
from PIL import Image, ImageDraw

import tarjeta_html

RAIZ = Path(__file__).resolve().parent.parent
SALIDA = RAIZ / "Celosia" / "Recursos" / "Muestras"
SEMILLA = 20261224

# Vectores A-D del plan (sección 8). Los espacios cuentan.
CADENAS = {
    "A": "M1MUESTRA/ANA         ETRZ7K2 MADLPAXX 9041 045Y014C0027 000",
    "B": "M1EJEMPLO/LUIS MR     EK9QF3M LPALHRXX 9318 172Y023A0102 04D>7180WM6171BXX 09990001230022A999240000001701XX XX XX00012345678    1PCNTRSLZ",
    "C": "M2PRUEBA/MARTA        EQ4ZT8P BCNFRAXX 9120 300J002K0008 03B>60B0MM6299BXX 2A9992400000033 1XX YY YY555000111      2PCYQ4ZT8P FRANRTYY 9007 301J005A0015 02C2A9992400000033 1YY YY YY555000111      2PCY",
    "D": "M1MUESTRA/ANA         ETRZ7K2 MADLPAXX 9041 045Y014C0027 03B>80B1WW7044BXX 2A9992400000050 0XX                     0PCN^110TRASLUZFIRMAFAKE",
}
LONGITUDES = {"A": 60, "B": 137, "C": 200, "D": 139}

SIMBOLOGIAS = {
    "A": ("pdf417", zxingcpp.BarcodeFormat.PDF417),
    "B": ("aztec", zxingcpp.BarcodeFormat.Aztec),
    "C": ("qr", zxingcpp.BarcodeFormat.QRCode),
    "D": ("dataMatrix", zxingcpp.BarcodeFormat.DataMatrix),
}
NOMBRE_ARCHIVO = {"pdf417": "pdf417", "aztec": "aztec", "qr": "qr", "dataMatrix": "datamatrix"}

# Datos condicionales impresos en cada tarjeta. Cada valor debe estar dentro de la cadena.
# Clave: ítem IATA (142 lleva el billete completo: código numérico + número de documento).
CONDICIONALES = {
    "A": {},
    "B": {142: "9992400000017", 236: "XX00012345678", 23: "0999000123"},
    "C": {142: "9992400000033", 236: "YY555000111"},
    "D": {142: "9992400000050"},
}
URL_QR_WEB = "https://example.com/"
MODULO_MINIMO = 4


def obligatorios(cadena: str) -> dict:
    """Campos de ancho fijo de la cabecera y del primer tramo."""
    nombre = cadena[2:22].strip()
    apellido, _, pila = nombre.partition("/")
    return {
        "apellido": apellido,
        "pila": pila,
        "localizador": cadena[23:30].strip(),
        "origen": cadena[30:33],
        "destino": cadena[33:36],
        "operadora": cadena[36:39].strip(),
        "vuelo": cadena[39:44].strip(),
        "dia": cadena[44:47],
        "cabina": cadena[47:48],
        "asiento": cadena[48:52].strip(),
        "secuencia": cadena[52:57].strip(),
    }


def codigo(formato: zxingcpp.BarcodeFormat, texto: str, lado_objetivo: int) -> Image.Image:
    """Código en blanco y negro con margen blanco y módulos de al menos MODULO_MINIMO píxeles."""
    minimo = zxingcpp.write_barcode(formato, texto, 0, 0, 0)
    alto, ancho = minimo.shape
    base = Image.frombuffer("L", (ancho, alto), bytes(minimo), "raw", "L", 0, 1)
    # Margen blanco de 4 módulos por lado (lo que pide QR, la más exigente de las cuatro).
    escala = max(MODULO_MINIMO, lado_objetivo // (max(base.size) + 8))
    grande = base.resize((base.width * escala, base.height * escala), Image.NEAREST)
    margen = 4 * escala
    lienzo = Image.new("L", (grande.width + 2 * margen, grande.height + 2 * margen), 255)
    lienzo.paste(grande, (margen, margen))
    return lienzo


def releer(imagen: Image.Image, esperado: str, que: str, tolerante: bool = False) -> bool:
    leidos = [r.text for r in zxingcpp.read_barcodes(imagen)]
    if esperado in leidos:
        return True
    if tolerante:
        return False
    sys.exit(f"ERROR: al releer {que} se obtuvo {leidos!r} y se esperaba {esperado!r}")


def caja_normalizada(caja: tuple, ancho: int, alto: int) -> dict:
    x0, y0, x1, y1 = caja
    return {
        "x": round(x0 / ancho, 5), "y": round(y0 / alto, 5),
        "ancho": round((x1 - x0) / ancho, 5), "alto": round((y1 - y0) / alto, 5),
    }


# Lo que una tarjeta impresa lleva y el código no. Horas y puertas inventadas.
IMPRESO = {
    "A": {"ciudad_origen": "Madrid", "ciudad_destino": "Gran Canaria", "fecha": "14 FEB", "hora": "07:35", "puerta": "H12"},
    "B": {"ciudad_origen": "Gran Canaria", "ciudad_destino": "Londres", "fecha": "21 JUN", "hora": "10:25", "puerta": "B14"},
    "C": {"ciudad_origen": "Barcelona", "ciudad_destino": "Fráncfort", "fecha": "27 OCT", "hora": "16:10", "puerta": "A07"},
    "D": {"ciudad_origen": "Madrid", "ciudad_destino": "Gran Canaria", "fecha": "14 FEB", "hora": "07:35", "puerta": "H12"},
}


def maqueta(letra: str) -> str:
    cadena = CADENAS[letra]
    datos = obligatorios(cadena) | IMPRESO[letra]
    extra = CONDICIONALES[letra]
    simbologia, formato = SIMBOLOGIAS[letra]
    datos["vuelo"] = f'{datos["operadora"]} {datos["vuelo"]}'
    datos["asiento"] = datos["asiento"].lstrip("0")
    datos["operado"] = "Vuelo operado por Garoé Air."
    datos |= {"billete": extra.get(142), "viajero": extra.get(236), "maleta": extra.get(23)}
    lineal = simbologia == "pdf417"
    return tarjeta_html.pagina(datos, codigo(formato, cadena, 1100 if lineal else 560), lineal)


def comprobar_cadenas() -> None:
    for letra, cadena in CADENAS.items():
        if len(cadena) != LONGITUDES[letra]:
            sys.exit(f"ERROR: la cadena {letra} mide {len(cadena)} y debería medir {LONGITUDES[letra]}")
        for item, valor in CONDICIONALES[letra].items():
            if valor not in cadena:
                sys.exit(f"ERROR: el valor impreso {valor!r} (ítem {item}) no está en la cadena {letra}")


def entrada(cadena, simbologia, imagen, cajas=None) -> dict:
    ancho, alto = imagen.size
    resultado = {"cadena": cadena, "simbologia": simbologia, "ancho": ancho, "alto": alto}
    if cajas is not None:
        resultado["cajaCodigo"] = caja_normalizada(cajas["codigo"], ancho, alto)
        resultado["textoSensible"] = [
            {"item": c["item"], "texto": c["texto"], "caja": caja_normalizada(c["caja"], ancho, alto)}
            for c in cajas["texto"]
        ]
    return resultado


def main() -> None:
    comprobar_cadenas()
    SALIDA.mkdir(parents=True, exist_ok=True)
    azar = random.Random(SEMILLA)
    oraculo: dict[str, dict] = {}

    # 1. Códigos sueltos.
    for letra, (simbologia, formato) in SIMBOLOGIAS.items():
        nombre = f"codigo-{letra}-{NOMBRE_ARCHIVO[simbologia]}.png"
        imagen = codigo(formato, CADENAS[letra], 480)
        releer(imagen, CADENAS[letra], nombre)
        imagen.save(SALIDA / nombre)
        oraculo[nombre] = entrada(CADENAS[letra], simbologia, imagen)

    # 2. Tarjetas ficticias.
    tarjetas: dict[str, tuple[Image.Image, dict]] = {}
    pintadas = tarjeta_html.pintar({letra: maqueta(letra) for letra in SIMBOLOGIAS})
    for letra, (simbologia, _) in SIMBOLOGIAS.items():
        nombre = f"tarjeta-{letra}.png"
        imagen, cajas = pintadas[letra]
        releer(imagen, CADENAS[letra], nombre)
        imagen.save(SALIDA / nombre, optimize=True)
        tarjetas[letra] = (imagen, cajas)
        oraculo[nombre] = entrada(CADENAS[letra], simbologia, imagen, cajas)

    # 3. La B girada 7 grados sobre un fondo de mesa, con ruido, en JPEG.
    original, _ = tarjetas["B"]
    original = original.resize((1600, 660), Image.LANCZOS)
    girada = original.convert("RGBA").rotate(7, resample=Image.BICUBIC, expand=True)
    mesa = Image.new("RGB", (girada.width + 160, girada.height + 160), (133, 94, 66))
    pixeles_mesa = mesa.load()
    for y in range(0, mesa.height, 3):  # veta de la madera, por bandas
        tono = azar.randint(-10, 10)
        for dy in range(3):
            if y + dy < mesa.height:
                for x in range(mesa.width):
                    pixeles_mesa[x, y + dy] = (133 + tono, 94 + tono, 66 + tono)
    mesa.paste(girada, (80, 80), girada)
    ruido = Image.frombytes("L", mesa.size, bytes(azar.randint(110, 146) for _ in range(mesa.width * mesa.height)))
    mesa = Image.blend(mesa, Image.merge("RGB", (ruido, ruido, ruido)), 0.12)
    nombre = "tarjeta-B-girada.jpg"
    mesa.save(SALIDA / nombre, "JPEG", quality=85)
    releer(Image.open(SALIDA / nombre), CADENAS["B"], nombre)
    oraculo[nombre] = entrada(CADENAS["B"], "aztec", mesa)

    # 4. Paisaje sin código: cielo, sol y montes dibujados.
    paisaje = Image.new("RGB", (1200, 800), (156, 200, 232))
    dibujo = ImageDraw.Draw(paisaje)
    for y in range(500):
        dibujo.line((0, y, 1200, y), fill=(156 + y // 12, 200 + y // 20, 232))
    dibujo.ellipse((880, 90, 1020, 230), fill=(252, 226, 138))
    dibujo.polygon([(0, 560), (260, 300), (520, 520), (760, 340), (1200, 600), (1200, 800), (0, 800)], fill=(72, 110, 84))
    dibujo.polygon([(0, 680), (400, 520), (820, 660), (1200, 560), (1200, 800), (0, 800)], fill=(52, 84, 62))
    if zxingcpp.read_barcodes(paisaje):
        sys.exit("ERROR: el paisaje no debería contener ningún código")
    paisaje.save(SALIDA / "sin-codigo.png")
    oraculo["sin-codigo.png"] = {"cadena": None, "simbologia": None, "ancho": 1200, "alto": 800}

    # 5. QR que no es una tarjeta de embarque.
    qr_web = codigo(zxingcpp.BarcodeFormat.QRCode, URL_QR_WEB, 480)
    releer(qr_web, URL_QR_WEB, "qr-web.png")
    qr_web.save(SALIDA / "qr-web.png")
    oraculo["qr-web.png"] = entrada(URL_QR_WEB, "qr", qr_web)

    # 6. PDF de una página con la tarjeta A (fechas fijas para que el archivo no cambie).
    fecha = time.gmtime(1798070400)  # 2026-12-24
    tarjetas["A"][0].save(SALIDA / "tarjeta-A.pdf", "PDF", resolution=300.0,
                          title="Tarjeta de muestra A", creationDate=fecha, modDate=fecha)
    oraculo["tarjeta-A.pdf"] = entrada(CADENAS["A"], "pdf417", tarjetas["A"][0], tarjetas["A"][1])

    (SALIDA / "muestras.json").write_text(
        json.dumps({"nota": "Generado por herramientas/generar_muestras.py. Cajas normalizadas, "
                            "origen arriba a la izquierda. Datos inventados.",
                    "muestras": oraculo}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"{len(oraculo)} muestras y muestras.json en {SALIDA.relative_to(RAIZ)}")


if __name__ == "__main__":
    main()
