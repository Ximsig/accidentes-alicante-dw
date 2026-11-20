"""Ejecuta consultas SPARQL sobre las tripletas generadas.

Carga rdf/salida/accidentes_alicante.ttl y rdf/mapeos/vocabularios.ttl en un
triplestore en memoria (Oxigraph) y lanza las consultas indicadas.

Uso (desde la raíz del repositorio):
    python rdf/scripts/consultar.py                         -> todas las de rdf/consultas/
    python rdf/scripts/consultar.py rdf/consultas/cu03_gravedad_por_meteorologia.rq
    python rdf/scripts/consultar.py --csv                   -> además guarda cada resultado en rdf/salida/resultados/
"""

import csv
import sys
import time
from pathlib import Path

from pyoxigraph import Literal, RdfFormat, Store

RAIZ = Path(__file__).resolve().parents[2]
GRAFOS = [RAIZ / "rdf" / "salida" / "accidentes_alicante.ttl", RAIZ / "rdf" / "mapeos" / "vocabularios.ttl"]
CONSULTAS = RAIZ / "rdf" / "consultas"
RESULTADOS = RAIZ / "rdf" / "salida" / "resultados"
SOLO_WIKIDATA = {"wikidata_municipios_alicante.rq"}  # se lanza contra Wikidata, no aquí


def texto(termino):
    if termino is None:
        return ""
    return termino.value if isinstance(termino, Literal) else str(termino.value)


def main():
    argumentos = [a for a in sys.argv[1:] if not a.startswith("--")]
    guardar_csv = "--csv" in sys.argv
    consultas = [Path(a) for a in argumentos] or sorted(
        f for f in CONSULTAS.glob("*.rq") if f.name not in SOLO_WIKIDATA)

    inicio = time.time()
    store = Store()
    for grafo in GRAFOS:
        store.bulk_load(path=str(grafo), format=RdfFormat.TURTLE)
    print(f"{len(store)} tripletas cargadas en {time.time() - inicio:.0f} s\n")

    for consulta in consultas:
        resultado = store.query(consulta.read_text(encoding="utf-8"))
        columnas = [v.value for v in resultado.variables]
        filas = [[texto(fila[c]) for c in columnas] for fila in resultado]

        print(f"== {consulta.name} ({len(filas)} filas)")
        anchos = [max([len(c)] + [len(f[i]) for f in filas[:25]]) for i, c in enumerate(columnas)]
        print("  ".join(c.ljust(a) for c, a in zip(columnas, anchos)))
        for f in filas[:25]:
            print("  ".join(v.ljust(a) for v, a in zip(f, anchos)))
        if len(filas) > 25:
            print(f"... ({len(filas) - 25} filas más)")
        print()

        if guardar_csv:
            RESULTADOS.mkdir(parents=True, exist_ok=True)
            with (RESULTADOS / f"{consulta.stem}.csv").open("w", encoding="utf-8", newline="") as fichero:
                escritor = csv.writer(fichero, lineterminator="\n")
                escritor.writerow(columnas)
                escritor.writerows(filas)


if __name__ == "__main__":
    main()
