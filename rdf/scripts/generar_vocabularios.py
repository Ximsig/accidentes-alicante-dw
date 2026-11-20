"""Genera los vocabularios controlados (listas de códigos de la DGT) en RDF.

Lee el diccionario oficial de la DGT (docs/fuentes/DGT_REFERENCIA_DICCIONARIO_VARIABLES_ACCIDENTES.xlsx)
y convierte cada lista de códigos usada en el proyecto en un schema:DefinedTermSet
con un schema:DefinedTerm por código. El resultado se guarda en
rdf/mapeos/vocabularios.ttl.

Uso (desde la raíz del repositorio):
    python rdf/scripts/generar_vocabularios.py
"""

from pathlib import Path

import openpyxl
from rdflib import Graph, Literal, Namespace, URIRef
from rdflib.namespace import RDF, XSD

RAIZ = Path(__file__).resolve().parents[2]
DICCIONARIO = RAIZ / "docs" / "fuentes" / "DGT_REFERENCIA_DICCIONARIO_VARIABLES_ACCIDENTES.xlsx"
SALIDA = RAIZ / "rdf" / "mapeos" / "vocabularios.ttl"

BASE = "https://ximsig.github.io/accidentes-alicante-dw/"
SDO = Namespace("https://schema.org/")
VOC = Namespace(BASE + "voc/")

# Hoja del diccionario -> (identificador del vocabulario, nombre legible)
LISTAS = {
    "ZONA": ("zona", "Zona de la vía"),
    "ZONA_AGRUPADA": ("zona-agrupada", "Zona agrupada (urbana / interurbana)"),
    "TIPO_VIA": ("tipo-via", "Tipo de vía"),
    "TITULARIDAD_VIA": ("titularidad-via", "Titularidad de la vía"),
    "TIPO_ACCIDENTE": ("tipo-accidente", "Tipo de accidente"),
    "CONDICION_METEO": ("condicion-meteo", "Condición meteorológica"),
    "CONDICION_ILUMINACION": ("condicion-iluminacion", "Condición de iluminación"),
    "CONDICION_FIRME": ("condicion-firme", "Estado del firme"),
    "CONDICION_NIEBLA": ("condicion-niebla", "Niebla"),
    "CONDICION_VIENTO": ("condicion-viento", "Viento"),
}

# El diccionario original trae algunas etiquetas cortadas; se corrigen aquí
CORRECCIONES = {
    ("CONDICION_ILUMINACION", "4"): "Sin luz natural y con iluminación artificial encendida",
    ("CONDICION_ILUMINACION", "5"): "Sin luz natural y con iluminación artificial no encendida",
}


def leer_lista(hoja):
    """Devuelve [(codigo, etiqueta)] de una hoja del diccionario."""
    filas = []
    for fila in hoja.iter_rows(values_only=True):
        codigo, etiqueta = fila[0], fila[1]
        if codigo is None or etiqueta is None or str(codigo).strip() in ("Valor", "."):
            continue
        etiqueta = " ".join(str(etiqueta).split())
        if etiqueta.isupper():  # "VÍAS URBANAS" -> "Vías urbanas"
            etiqueta = etiqueta.capitalize()
        filas.append((str(codigo).strip(), etiqueta))
    return filas


def main():
    libro = openpyxl.load_workbook(DICCIONARIO, read_only=True)
    g = Graph()
    g.bind("schema", SDO)
    g.bind("voc", VOC)

    total = 0
    for nombre_hoja, (id_voc, nombre) in LISTAS.items():
        g.bind(id_voc, Namespace(f"{VOC}{id_voc}/"))  # p. ej. condicion-meteo:3
        conjunto = VOC[id_voc]
        g.add((conjunto, RDF.type, SDO.DefinedTermSet))
        g.add((conjunto, SDO.name, Literal(nombre, lang="es")))
        g.add((conjunto, SDO.identifier, Literal(nombre_hoja)))
        g.add((conjunto, SDO.isBasedOn, URIRef(
            "https://www.dgt.es/export/sites/web-DGT/.galleries/downloads/dgt-en-cifras/24h/Diccionario_Tabla_Accidentes.xlsx")))

        for codigo, etiqueta in leer_lista(libro[nombre_hoja]):
            etiqueta = CORRECCIONES.get((nombre_hoja, codigo), etiqueta)
            termino = VOC[f"{id_voc}/{codigo}"]
            g.add((termino, RDF.type, SDO.DefinedTerm))
            g.add((termino, SDO.termCode, Literal(codigo)))
            g.add((termino, SDO.name, Literal(etiqueta, lang="es")))
            g.add((termino, SDO.inDefinedTermSet, conjunto))
            g.add((conjunto, SDO.hasDefinedTerm, termino))
            total += 1

    SALIDA.parent.mkdir(parents=True, exist_ok=True)
    g.serialize(SALIDA, format="turtle", encoding="utf-8")
    print(f"{len(LISTAS)} vocabularios, {total} términos, {len(g)} tripletas -> {SALIDA.relative_to(RAIZ)}")


if __name__ == "__main__":
    main()
