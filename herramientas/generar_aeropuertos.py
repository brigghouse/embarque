#!/usr/bin/env python3
"""Genera Compartido/Recursos/aeropuertos.json (código IATA -> ciudad) desde OurAirports.

Fuente: airports.csv de https://ourairports.com/data/ (dominio público).
Uso: python3 herramientas/generar_aeropuertos.py airports.csv
Solo aeropuertos con código IATA de tres letras y servicio regular.
"""
import csv
import json
import pathlib
import re
import sys

PESO = {"large_airport": 3, "medium_airport": 2, "small_airport": 1}
# La fuente da «Gran Canaria Island» para LPA.
CORRECCIONES = {"LPA": "Gran Canaria"}
SALIDA = pathlib.Path(__file__).resolve().parent.parent / "Compartido/Recursos/aeropuertos.json"


def principal(origen):
    elegidos = {}
    with open(origen, encoding="utf-8", newline="") as archivo:
        for fila in csv.DictReader(archivo):
            codigo = fila["iata_code"].strip().upper()
            ciudad = fila["municipality"].strip()
            if fila["scheduled_service"] != "yes" or not re.fullmatch("[A-Z]{3}", codigo) or not ciudad:
                continue
            ciudad = re.sub(r"\s*\(.*?\)\s*", " ", ciudad).strip() or ciudad
            ciudad = ciudad.split(",")[0].split("/")[0].strip()
            peso = PESO.get(fila["type"], 0)
            if codigo not in elegidos or peso > elegidos[codigo][0]:
                elegidos[codigo] = (peso, ciudad)
    tabla = {codigo: CORRECCIONES.get(codigo, ciudad) for codigo, (_, ciudad) in sorted(elegidos.items())}
    SALIDA.write_text(json.dumps(tabla, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(len(tabla), "aeropuertos,", SALIDA.stat().st_size, "bytes")


if __name__ == "__main__":
    principal(sys.argv[1])
