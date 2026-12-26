#!/usr/bin/env python3
"""Falla si el código lee los argumentos de arranque fuera de `#if DEBUG`: en la app publicada
no puede haber opciones de prueba. Uso: comprobar_argumentos.py <carpeta> [...]"""
import pathlib, re, sys

LEE = re.compile(r"ProcessInfo\.processInfo\.(arguments|environment)|CommandLine\.arguments")
malos = []
if not sys.argv[1:]:
    sys.exit("Falta la carpeta.")
for raiz in sys.argv[1:]:
    ficheros = sorted(pathlib.Path(raiz).rglob("*.swift"))
    if not ficheros:
        sys.exit(f"{raiz}: no hay código que comprobar.")
    for f in ficheros:
        pila = []
        for n, linea in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            t = linea.strip()
            if t.startswith("#if"):
                pila.append(t == "#if DEBUG")
            elif t.startswith("#else") or t.startswith("#elseif"):
                pila[-1] = False
            elif t.startswith("#endif"):
                pila.pop()
            elif not t.startswith("//") and LEE.search(linea) and not any(pila):
                malos.append(f"{f}:{n}: {t}")
print("\n".join(malos) or "Argumentos de arranque: solo en Debug.")
sys.exit(bool(malos))
