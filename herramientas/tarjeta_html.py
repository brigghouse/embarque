"""Maqueta de la tarjeta de embarque de muestra: una aerolínea inventada, «Garoé Air».

Proporción de un cupón ATB (203 x 82 mm) a 2400 px de ancho, con matriz y talón. Es un diseño propio:
no copia la tarjeta de ninguna aerolínea y lleva «MUESTRA» en las dos partes. Lo pinta Chromium con
Playwright, que además da la caja exacta de cada dato para el oráculo de las pruebas.

Tipografías (solo desarrollo; en la app quedan dibujadas en la imagen): Inter y B612, las dos con
licencia SIL OFL 1.1, en `fuentes/`. Avión: Phosphor Icons, licencia MIT.
"""
from __future__ import annotations

import base64
import io
from pathlib import Path

from PIL import Image

ANCHO, ALTO = 2400, 990
FUENTES = Path(__file__).resolve().parent / "fuentes"
AVION = "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 256 256'><path d='M240,136v32a8,8,0,0,1-8,8,7.61,7.61,0,0,1-1.57-.16L156,161v23.73l17.66,17.65A8,8,0,0,1,176,208v24a8,8,0,0,1-11,7.43l-37-14.81L91,239.43A8,8,0,0,1,80,232V208a8,8,0,0,1,2.34-5.66L100,184.69V161L25.57,175.84A7.61,7.61,0,0,1,24,176a8,8,0,0,1-8-8V136a8,8,0,0,1,4.42-7.16L100,89.06V44a28,28,0,0,1,56,0V89.06l79.58,39.78A8,8,0,0,1,240,136Z'/></svg>"


def _fuentes() -> str:
    reglas = []
    for familia, archivo, pesos in (("B612", "b612", (400, 700)), ("Inter", "inter", (400, 500, 600, 700))):
        for peso in pesos:
            datos = base64.b64encode((FUENTES / f"{archivo}-latin-{peso}-normal.woff2").read_bytes()).decode()
            reglas.append(f"@font-face{{font-family:{familia};font-weight:{peso};"
                          f"src:url(data:font/woff2;base64,{datos}) format('woff2')}}")
    return "".join(reglas)


ESTILO = """
*{box-sizing:border-box;margin:0;padding:0}
body{width:2400px;height:990px;background:#fff;color:#111418;font-family:Inter;position:relative;overflow:hidden}
.banda{position:absolute;left:0;top:0;width:2400px;height:128px;background:#17375e;color:#fff}
.banda:after{content:"";position:absolute;left:0;right:0;bottom:-10px;height:10px;background:#f2a61d}
.banda>*{position:absolute;top:0;height:128px;display:flex;align-items:center}
.logo{font-weight:700;font-size:56px;letter-spacing:-1.5px}
.titulo{font-size:31px;font-weight:500}
.muestra{font-weight:700;font-size:44px;letter-spacing:3px}
.corte{position:absolute;left:1748px;top:0;height:990px;border-left:5px dotted #a9afb8}
.c{position:absolute;white-space:nowrap}
.c .r{font-size:25px;line-height:30px;color:#4c5561;font-weight:500}
.c .v{font-family:B612;font-weight:700;line-height:1.16;margin-top:4px}
.ciudad{font-size:29px;font-weight:500;color:#111418;line-height:36px}
.iata{font-family:B612;font-weight:700;line-height:1}
.raya{position:absolute;height:2px;background:#d3d7dd}
.caja{position:absolute;border:3px solid #111418;border-radius:10px}
.nota{position:absolute;font-size:22px;color:#4c5561;white-space:nowrap}
.avion{position:absolute}.avion svg{width:100%;height:100%;fill:#17375e;transform:rotate(90deg)}
img{position:absolute;image-rendering:pixelated}
"""


def _campo(x: int, y: int, rotulo: str, valor: str, tamano: int = 46, item: int | None = None) -> str:
    if item is None:
        dentro = valor
    else:
        # Cada palabra del valor, con su caja: apellido y nombre se tapan por separado.
        partes = valor if isinstance(valor, list) else [valor]
        dentro = " ".join(f'<span data-item="{item}">{parte}</span>' for parte in partes)
    return (f'<div class="c" style="left:{x}px;top:{y}px"><div class="r">{rotulo}</div>'
            f'<div class="v" style="font-size:{tamano}px">{dentro}</div></div>')


def _ruta(x: int, y: int, tamano: int, d: dict, paso: int) -> str:
    avion = int(tamano * 0.72)
    return (
        f'<div class="c" style="left:{x}px;top:{y}px"><div class="ciudad">{d["ciudad_origen"]}</div>'
        f'<div class="iata" style="font-size:{tamano}px">{d["origen"]}</div></div>'
        f'<div class="avion" style="left:{x + paso - avion - int(tamano * .32)}px;top:{y + 36 + (tamano - avion) // 2}px;'
        f'width:{avion}px;height:{avion}px">{AVION}</div>'
        f'<div class="c" style="left:{x + paso}px;top:{y}px"><div class="ciudad">{d["ciudad_destino"]}</div>'
        f'<div class="iata" style="font-size:{tamano}px">{d["destino"]}</div></div>'
    )


def pagina(d: dict, codigo: Image.Image, lineal: bool) -> str:
    memoria = io.BytesIO()
    codigo.save(memoria, "PNG")
    codigo_url = "data:image/png;base64," + base64.b64encode(memoria.getvalue()).decode()
    M, T = 70, 1810  # márgenes de la matriz y del talón
    p = [
        '<div class="banda">',
        f'<div class="logo" style="left:{M}px">Garoé Air</div>',
        '<div class="titulo" style="left:550px">Tarjeta de embarque&nbsp;&nbsp;Boarding pass</div>',
        '<div class="muestra" style="right:712px">MUESTRA</div>',
        f'<div class="logo" style="left:{T}px;font-size:44px">Garoé Air</div>',
        '<div class="muestra" style="right:60px;font-size:36px">MUESTRA</div>',
        '</div><div class="corte"></div>',
    ]
    nombre = [d["apellido"], d["pila"]]
    p.append(_campo(M, 172, "Nombre&nbsp; Name", nombre, 52, 11))
    p.append(_ruta(M, 306, 128, d, 480))
    p.append(_campo(M, 520, "Vuelo&nbsp; Flight", d["vuelo"], 56))
    p.append(_campo(M + 390, 520, "Fecha&nbsp; Date", d["fecha"], 56))
    p.append(_campo(M + 700, 520, "Clase&nbsp; Class", d["cabina"], 56))
    p.append(_campo(M + 940, 520, "Sec.&nbsp; Seq.", d["secuencia"], 56, 107))
    # Lo que se busca al embarcar, a la derecha de la ruta y en grande.
    if lineal:
        p.append('<div class="caja" style="left:1010px;top:300px;width:682px;height:184px"></div>')
        p.append(_campo(1034, 318, "Embarque&nbsp; Boarding", d["hora"], 78))
        p.append(_campo(1310, 318, "Puerta&nbsp; Gate", d["puerta"], 78))
        p.append(_campo(1510, 318, "Asiento&nbsp; Seat", d["asiento"], 78))
        p.append(_campo(M + 1190, 520, "Localizador&nbsp; Booking ref.", d["localizador"], 56, 7))
        ancho = 1130
        p.append(f'<img data-codigo src="{codigo_url}" style="left:{M - 24}px;top:640px;width:{ancho}px;height:{round(ancho * codigo.height / codigo.width)}px">')
        p.append('<div class="nota" style="left:1230px;top:730px">La puerta cierra 15 min antes de la salida.</div>')
        p.append('<div class="nota" style="left:1230px;top:762px">Gate closes 15 min before departure.</div>')
        p.append(f'<div class="nota" style="left:1230px;top:826px">{d["operado"]}</div>')
    else:
        p.append(_campo(M, 656, "Embarque&nbsp; Boarding", d["hora"], 84))
        p.append(_campo(M + 390, 656, "Puerta&nbsp; Gate", d["puerta"], 84))
        p.append(_campo(M + 700, 656, "Asiento&nbsp; Seat", d["asiento"], 84))
        p.append(f'<div class="raya" style="left:{M}px;top:808px;width:1610px"></div>')
        p.append(_campo(M, 830, "Localizador&nbsp; Booking ref.", d["localizador"], 46, 7))
        x = M + 390
        for rotulo, clave, item, paso in (("Billete&nbsp; Ticket", "billete", 142, 440),
                                          ("Viajero frecuente&nbsp; Frequent flyer", "viajero", 236, 470),
                                          ("Equipaje&nbsp; Bag tag", "maleta", 23, 0)):
            if d.get(clave):
                p.append(_campo(x, 830, rotulo, d[clave], 40, item))
                x += paso
        lado = 560
        p.append(f'<img data-codigo src="{codigo_url}" style="left:{1720 - lado}px;top:196px;width:{lado}px;height:{lado}px">')
        p.append(f'<div class="nota" style="left:{M}px;top:938px">La puerta cierra 15 min antes de la salida.&nbsp; Gate closes 15 min before departure.&nbsp; {d["operado"]}</div>')
    # Talón.
    p.append(_campo(T, 172, "Nombre&nbsp; Name", nombre, 38, 11))
    p.append(_ruta(T, 296, 88, d, 320))
    p.append(_campo(T, 470, "Vuelo&nbsp; Flight", d["vuelo"], 46))
    p.append(_campo(T + 320, 470, "Fecha&nbsp; Date", d["fecha"], 46))
    p.append(_campo(T, 590, "Asiento&nbsp; Seat", d["asiento"], 84))
    p.append(_campo(T + 320, 590, "Puerta&nbsp; Gate", d["puerta"], 84))
    p.append(f'<div class="raya" style="left:{T}px;top:750px;width:530px"></div>')
    p.append(_campo(T, 776, "Localizador&nbsp; Booking ref.", d["localizador"], 46, 7))
    p.append(_campo(T + 370, 776, "Sec.&nbsp; Seq.", d["secuencia"], 46, 107))
    p.append(f'<div class="nota" style="left:{T}px;top:938px">No válida para viajar.&nbsp; Not valid for travel.</div>')
    return f'<!doctype html><meta charset="utf-8"><style>{_fuentes()}{ESTILO}</style><body>{"".join(p)}</body>'


def pintar(paginas: dict[str, str]) -> dict[str, tuple[Image.Image, dict]]:
    """Cada página, como imagen y con las cajas en píxeles del código y de los datos sensibles."""
    from playwright.sync_api import sync_playwright

    salida = {}
    with sync_playwright() as pw:
        navegador = pw.chromium.launch(channel="chrome")
        hoja = navegador.new_page(viewport={"width": ANCHO, "height": ALTO})
        for clave, html in paginas.items():
            hoja.set_content(html)
            hoja.evaluate("document.fonts.ready")
            imagen = Image.open(io.BytesIO(hoja.screenshot(type="png"))).convert("RGB")
            cajas = hoja.evaluate("""() => {
                const caja = e => { const r = e.getBoundingClientRect(); return [r.left, r.top, r.right, r.bottom] };
                return {codigo: caja(document.querySelector('[data-codigo]')),
                        texto: [...document.querySelectorAll('[data-item]')].map(e =>
                            ({item: +e.dataset.item, texto: e.textContent, caja: caja(e)}))};
            }""")
            # La caja de línea es más alta que la letra: se ajusta a la tinta.
            for texto in cajas["texto"]:
                texto["caja"] = _tinta(imagen, texto["caja"])
            salida[clave] = (imagen, cajas)
        navegador.close()
    return salida


def _tinta(imagen: Image.Image, caja: list[float]) -> tuple[int, int, int, int]:
    x0, y0, x1, y1 = (round(v) for v in caja)
    recorte = imagen.crop((x0, y0, x1, y1)).convert("L").point(lambda v: 255 if v < 128 else 0)
    a, b, c, d = recorte.getbbox()
    return x0 + a, y0 + b, x0 + c, y0 + d
