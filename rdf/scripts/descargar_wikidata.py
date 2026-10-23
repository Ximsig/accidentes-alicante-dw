"""Descarga de Wikidata los municipios de la provincia de Alicante.

Lanza la consulta rdf/consultas/wikidata_municipios_alicante.rq contra el
endpoint público de Wikidata y guarda el resultado en
data/external/wikidata_municipios_alicante.csv.

Uso (desde la raíz del repositorio):
    python rdf/scripts/descargar_wikidata.py
"""

import csv
import io
import sys
import urllib.parse
import urllib.request
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
CONSULTA = RAIZ / "rdf" / "consultas" / "wikidata_municipios_alicante.rq"
SALIDA = RAIZ / "data" / "external" / "wikidata_municipios_alicante.csv"
ENDPOINT = "https://query.wikidata.org/sparql"
MUNICIPIOS_ESPERADOS = 141  # municipios de la provincia de Alicante


def main() -> int:
    consulta = CONSULTA.read_text(encoding="utf-8")
    url = ENDPOINT + "?" + urllib.parse.urlencode({"query": consulta})
    peticion = urllib.request.Request(
        url,
        headers={
            "Accept": "text/csv",
            # Wikidata pide identificar al cliente con un User-Agent propio
            "User-Agent": "accidentes-alicante-dw/1.0 (proyecto APD, Universidad de Alicante)",
        },
    )
    with urllib.request.urlopen(peticion, timeout=120) as respuesta:
        contenido = respuesta.read().decode("utf-8")

    filas = list(csv.DictReader(io.StringIO(contenido)))
    codigos = {fila["codigoINE"] for fila in filas}

    # Limpieza: QID corto y coordenadas separadas en lat/lon
    salida = []
    for fila in filas:
        lon = lat = ""
        if fila.get("coord", "").startswith("Point("):
            lon, lat = fila["coord"][6:-1].split()
        salida.append({
            "codigo_ine": fila["codigoINE"],
            "nombre_wikidata": fila["municipioLabel"],
            "wikidata_qid": fila["municipio"].rsplit("/", 1)[-1],
            "wikidata_uri": fila["municipio"],
            "poblacion": fila.get("poblacion", "").split(".")[0],
            "superficie_km2": fila.get("superficie_km2", ""),
            "latitud": lat,
            "longitud": lon,
        })

    SALIDA.parent.mkdir(parents=True, exist_ok=True)
    with SALIDA.open("w", encoding="utf-8", newline="") as f:
        escritor = csv.DictWriter(f, fieldnames=list(salida[0].keys()))
        escritor.writeheader()
        escritor.writerows(salida)

    print(f"{len(salida)} filas, {len(codigos)} municipios distintos -> {SALIDA.relative_to(RAIZ)}")
    if len(codigos) != MUNICIPIOS_ESPERADOS or len(salida) != len(codigos):
        print(f"AVISO: se esperaban {MUNICIPIOS_ESPERADOS} municipios sin duplicados. Revisar.")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
