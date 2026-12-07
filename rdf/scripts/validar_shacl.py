"""Valida las tripletas RDF con las formas SHACL de rdf/shapes/.

Uso, desde la raíz del repositorio:
    python rdf/scripts/validar_shacl.py                 # grafo completo
    python rdf/scripts/validar_shacl.py --ejemplo       # solo el extracto de ejemplo
    python rdf/scripts/validar_shacl.py --datos rdf/shapes/pruebas/accidente_invalido.ttl

Siempre se cargan también los vocabularios de la DGT (rdf/mapeos/vocabularios.ttl),
porque las formas comprueban que cada código apunte a un schema:DefinedTerm.
El informe completo se guarda en rdf/salida/validacion/.
Devuelve código 0 si el grafo es conforme (los avisos no cuentan como fallo) y 1 si no.
"""
import argparse
import sys
import time
from collections import Counter
from pathlib import Path

from pyshacl import validate
from rdflib import Graph, Namespace
from rdflib.namespace import RDF

RAIZ = Path(__file__).resolve().parents[2]
RDF_DIR = RAIZ / "rdf"
SHAPES = RDF_DIR / "shapes" / "accidentes_shapes.ttl"
VOCABULARIOS = RDF_DIR / "mapeos" / "vocabularios.ttl"
GRAFO = RDF_DIR / "salida" / "accidentes_alicante.ttl"
EJEMPLO = RDF_DIR / "mapeos" / "ejemplo_accidentes.ttl"
SALIDA = RDF_DIR / "salida" / "validacion"
SH = Namespace("http://www.w3.org/ns/shacl#")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    grupo = parser.add_mutually_exclusive_group()
    grupo.add_argument("--ejemplo", action="store_true", help="valida rdf/mapeos/ejemplo_accidentes.ttl")
    grupo.add_argument("--datos", type=Path, help="valida otro fichero Turtle")
    args = parser.parse_args()

    datos = args.datos if args.datos else (EJEMPLO if args.ejemplo else GRAFO)
    datos = datos if datos.is_absolute() else (Path.cwd() / datos)

    t0 = time.time()
    g = Graph()
    g.parse(datos, format="turtle")
    g.parse(VOCABULARIOS, format="turtle")
    shapes = Graph().parse(SHAPES, format="turtle")
    print(f"Datos: {datos.relative_to(RAIZ) if datos.is_relative_to(RAIZ) else datos} "
          f"+ vocabularios -> {len(g):,} tripletas ({time.time() - t0:.0f} s)")

    t1 = time.time()
    conforme, informe, texto = validate(g, shacl_graph=shapes, inference="none", allow_warnings=True)
    print(f"Validación SHACL en {time.time() - t1:.0f} s")

    resultados = list(informe.subjects(RDF.type, SH.ValidationResult))
    severidad = Counter(str(informe.value(r, SH.resultSeverity)).split("#")[-1] for r in resultados)
    mensajes = Counter(
        (str(informe.value(r, SH.resultSeverity)).split("#")[-1], str(informe.value(r, SH.resultMessage)))
        for r in resultados
    )

    SALIDA.mkdir(parents=True, exist_ok=True)
    nombre = datos.stem
    (SALIDA / f"informe_{nombre}.txt").write_text(texto, encoding="utf-8")
    informe.serialize(SALIDA / f"informe_{nombre}.ttl", format="turtle")

    resumen = [
        f"Fichero validado: {datos.name}",
        f"Tripletas (con vocabularios): {len(g)}",
        f"Conforme: {'SÍ' if conforme else 'NO'}",
        f"Violaciones: {severidad.get('Violation', 0)}",
        f"Avisos: {severidad.get('Warning', 0)}",
        "",
        "Resultados agrupados por mensaje:",
    ] + [f"  [{sev}] x{n}: {msg}" for (sev, msg), n in mensajes.most_common()]
    (SALIDA / f"resumen_{nombre}.txt").write_text("\n".join(resumen) + "\n", encoding="utf-8")
    print("\n".join(resumen))
    print(f"\nInforme completo en {SALIDA.relative_to(RAIZ)}/")
    return 0 if conforme else 1


if __name__ == "__main__":
    sys.exit(main())
