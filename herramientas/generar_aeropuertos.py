#!/usr/bin/env python3
"""Genera Compartido/Recursos/aeropuertos.json: código IATA -> ciudad en español y en inglés.

Fuentes:
- airports.csv de https://ourairports.com/data/ (dominio público): qué aeropuertos hay y su municipio.
- Wikidata (CC0): ciudad a la que sirve (P931) cada código IATA (P238), con sus nombres. Consulta en
  https://query.wikidata.org/sparql, con Accept: application/sparql-results+json:

    SELECT ?iata ?es ?en WHERE { ?a wdt:P238 ?iata . ?a wdt:P931 ?c .
      OPTIONAL { ?c rdfs:label ?es FILTER(lang(?es)="es") }
      OPTIONAL { ?c rdfs:label ?en FILTER(lang(?en)="en") } }

Uso: python3 herramientas/generar_aeropuertos.py airports.csv wikidata.json
Solo códigos de tres letras con servicio regular. Sin nombre español fiable, «es» falta y la app
enseña solo el código.
"""
import collections
import csv
import json
import pathlib
import re
import sys

PESO = {"large_airport": 3, "medium_airport": 2, "small_airport": 1}
# La fuente da «Gran Canaria Island» para LPA; Basilea sirve a tres ciudades.
CORRECCIONES = {"LPA": ("Gran Canaria", "Gran Canaria"), "BSL": ("Basilea", "Basel"),
                "ACE": ("Lanzarote", "Lanzarote"), "OSL": ("Oslo", "Oslo")}
SALIDA = pathlib.Path(__file__).resolve().parent.parent / "Compartido/Recursos/aeropuertos.json"
# En estos países el nombre local ya es el español.
HISPANOS = set("ES MX AR CO PE CL VE EC BO PY UY CR PA GT HN NI SV CU DO".split())
# Zonas, no ciudades: se descartan si hay otra candidata.
ZONA = re.compile(r"(?i)regi[oó]n|metropolitan|provinc|county|condado|distri[ct]|lombard|prefect|departament|estado de")


def municipios(origen):
    elegidos = {}
    with open(origen, encoding="utf-8", newline="") as archivo:
        for fila in csv.DictReader(archivo):
            codigo, ciudad = fila["iata_code"].strip().upper(), fila["municipality"].strip()
            if fila["scheduled_service"] != "yes" or not re.fullmatch("[A-Z]{3}", codigo) or not ciudad:
                continue
            ciudad = (re.sub(r"\s*\(.*?\)\s*", " ", ciudad).strip() or ciudad).split(",")[0].split("/")[0].strip()
            peso = PESO.get(fila["type"], 0)
            if codigo not in elegidos or peso > elegidos[codigo][0]:
                elegidos[codigo] = (peso, ciudad, fila["iso_country"] in HISPANOS)
    return {codigo: (ciudad, hispano) for codigo, (_, ciudad, hispano) in elegidos.items()}


def limpio(nombre):
    if not nombre:
        return None
    nombre = re.sub(r"^(Provincia|Ciudad) de (?=(Chiang|Chumphon|Dali|Battambang))", "", nombre)
    return re.sub(r"\s*\(.*?\)", "", nombre).split(",")[0].strip() or None


def principal(csv_aeropuertos, json_wikidata):
    servidas = collections.defaultdict(list)
    for fila in json.load(open(json_wikidata, encoding="utf-8"))["results"]["bindings"]:
        par = tuple(limpio(fila.get(i, {}).get("value")) for i in ("es", "en"))
        if par not in servidas[fila["iata"]["value"]]:
            servidas[fila["iata"]["value"]].append(par)
    tabla = {}
    for codigo, (municipio, hispano) in sorted(municipios(csv_aeropuertos).items()):
        pares = servidas.get(codigo, [])
        iguales = [p for p in pares if municipio in p]
        ciudades = [p for p in pares if not ZONA.search(" ".join(filter(None, p)))]
        if codigo in CORRECCIONES:
            es, en = CORRECCIONES[codigo]
        elif iguales:
            es, en = iguales[0][0], municipio if municipio == iguales[0][1] else iguales[0][1] or municipio
        elif len(ciudades) == 1:
            es, en = ciudades[0][0], ciudades[0][1] or municipio
        else:
            es, en = municipio if hispano else None, municipio
        tabla[codigo] = {k: v for k, v in (("es", es), ("en", en)) if v}
    SALIDA.write_text(json.dumps(tabla, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(len(tabla), "aeropuertos,", sum("es" in v for v in tabla.values()), "con nombre en español,", SALIDA.stat().st_size, "bytes")


if __name__ == "__main__":
    principal(sys.argv[1], sys.argv[2])
