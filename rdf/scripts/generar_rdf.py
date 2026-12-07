"""Genera las tripletas RDF (schema.org) del proyecto a partir de los datos procesados.

Entradas (rutas relativas a la raíz del repositorio):
    data/processed/DGT_PROCESADO_ALICANTE_ACCIDENTES_UNIFICADOS_2023_2024.csv
    data/processed/INE_PROCESADO_ALICANTE_POBLACION_MUNICIPIOS_2023_2024.csv
    data/processed/AEMET_PROCESADO_ALICANTE_METEO_MENSUAL_ESTACIONES_2023_2024.csv
    data/processed/AEMET_PROCESADO_ALICANTE_NORMALES_CLIMATICAS_1991_2020.csv
    data/external/wikidata_municipios_alicante.csv   (rdf/scripts/descargar_wikidata.py)
    rdf/mapeos/vocabularios.ttl                      (rdf/scripts/generar_vocabularios.py)

Salida:
    rdf/salida/accidentes_alicante.ttl      grafo completo
    rdf/mapeos/ejemplo_accidentes.ttl       extracto con 3 accidentes (opción --ejemplo)

El mapeo que implementa este script está documentado en rdf/mapeos/mapeo_schema_org.md.

Uso (desde la raíz del repositorio):
    python rdf/scripts/generar_rdf.py
    python rdf/scripts/generar_rdf.py --ejemplo
"""

import sys
from decimal import Decimal
from pathlib import Path

import pandas as pd
from rdflib import BNode, Graph, Literal, Namespace, URIRef
from rdflib.namespace import RDF, XSD

RAIZ = Path(__file__).resolve().parents[2]
PROCESADOS = RAIZ / "data" / "processed"
ENTRADA_DGT = PROCESADOS / "DGT_PROCESADO_ALICANTE_ACCIDENTES_UNIFICADOS_2023_2024.csv"
ENTRADA_INE = PROCESADOS / "INE_PROCESADO_ALICANTE_POBLACION_MUNICIPIOS_2023_2024.csv"
ENTRADA_METEO = PROCESADOS / "AEMET_PROCESADO_ALICANTE_METEO_MENSUAL_ESTACIONES_2023_2024.csv"
ENTRADA_NORMALES = PROCESADOS / "AEMET_PROCESADO_ALICANTE_NORMALES_CLIMATICAS_1991_2020.csv"
ENTRADA_WIKIDATA = RAIZ / "data" / "external" / "wikidata_municipios_alicante.csv"
VOCABULARIOS = RAIZ / "rdf" / "mapeos" / "vocabularios.ttl"
SALIDA = RAIZ / "rdf" / "salida" / "accidentes_alicante.ttl"
SALIDA_EJEMPLO = RAIZ / "rdf" / "mapeos" / "ejemplo_accidentes.ttl"

# Accidentes del ejemplo: interurbano con lluvia, urbano mortal y municipio < 5.000 hab.
IDS_EJEMPLO = ["2023-1936", "2023-99472", "2024-1715"]

# ---------------------------------------------------------------------------
# Espacios de nombres
# ---------------------------------------------------------------------------
BASE = "https://ximsig.github.io/accidentes-alicante-dw/"
SDO = Namespace("https://schema.org/")
WD = Namespace("http://www.wikidata.org/entity/")
ID = {nombre: Namespace(f"{BASE}id/{nombre}/") for nombre in (
    "accidente", "lugar", "municipio", "provincia", "carretera", "dataset",
    "poblacion", "estacion", "meteo", "climatologia")}
VOC = Namespace(BASE + "voc/")

DIAS_SEMANA = {  # código DGT -> (etiqueta, enumeración de schema.org)
    "1": ("Lunes", SDO.Monday), "2": ("Martes", SDO.Tuesday), "3": ("Miércoles", SDO.Wednesday),
    "4": ("Jueves", SDO.Thursday), "5": ("Viernes", SDO.Friday), "6": ("Sábado", SDO.Saturday),
    "7": ("Domingo", SDO.Sunday),
}

# Columna DGT -> (lista de códigos, nombre legible). Van en el accidente (schema:Event).
CODIGOS_ACCIDENTE = {
    "TIPO_ACCIDENTE": ("tipo-accidente", "Tipo de accidente"),
    "CONDICION_METEO": ("condicion-meteo", "Condición meteorológica"),
    "CONDICION_ILUMINACION": ("condicion-iluminacion", "Condición de iluminación"),
    "CONDICION_FIRME": ("condicion-firme", "Estado del firme"),
    "CONDICION_NIEBLA": ("condicion-niebla", "Niebla"),
    "CONDICION_VIENTO": ("condicion-viento", "Viento"),
}
# Van en el lugar (schema:Place).
CODIGOS_LUGAR = {
    "ZONA_AGRUPADA": ("zona-agrupada", "Zona agrupada"),
    "ZONA": ("zona", "Zona"),
    "TIPO_VIA": ("tipo-via", "Tipo de vía"),
    "TITULARIDAD_VIA": ("titularidad-via", "Titularidad de la vía"),
}
# Totales a 30 días (oficiales, Orden INT/2223/2014).
VICTIMAS = {
    "TOTAL_MU30DF": ("Fallecidos a 30 días", "personas"),
    "TOTAL_HG30DF": ("Heridos hospitalizados a 30 días", "personas"),
    "TOTAL_HL30DF": ("Heridos no hospitalizados a 30 días", "personas"),
    "TOTAL_VICTIMAS_30DF": ("Total de víctimas a 30 días", "personas"),
    "TOTAL_VEHICULOS": ("Vehículos implicados", "vehículos"),
}
# Columna AEMET mensual -> (propertyID, nombre, tipo, unitCode UN/CEFACT, unitText)
VARIABLES_METEO = {
    "precipitacion_mensual_mm": ("PRECIPITACION_MENSUAL", "Precipitación mensual", XSD.decimal, "MMT", "mm"),
    "temperatura_media_c": ("TEMPERATURA_MEDIA", "Temperatura media", XSD.decimal, "CEL", "°C"),
    "media_maximas_c": ("TEMPERATURA_MEDIA_MAXIMAS", "Media de las temperaturas máximas", XSD.decimal, "CEL", "°C"),
    "media_minimas_c": ("TEMPERATURA_MEDIA_MINIMAS", "Media de las temperaturas mínimas", XSD.decimal, "CEL", "°C"),
    "dias_lluvia": ("DIAS_LLUVIA", "Días de lluvia", XSD.integer, "DAY", "días"),
    "dias_niebla": ("DIAS_NIEBLA", "Días de niebla", XSD.integer, "DAY", "días"),
    "dias_tormenta": ("DIAS_TORMENTA", "Días de tormenta", XSD.integer, "DAY", "días"),
    "humedad_relativa_pct": ("HUMEDAD_RELATIVA", "Humedad relativa media", XSD.decimal, "P1", "%"),
}
VARIABLES_NORMALES = {
    "precipitacion_media_historica_mm": ("PRECIPITACION_MEDIA_HISTORICA", "Precipitación media mensual 1991-2020", XSD.decimal, "MMT", "mm"),
    "temperatura_media_historica_c": ("TEMPERATURA_MEDIA_HISTORICA", "Temperatura media mensual 1991-2020", XSD.decimal, "CEL", "°C"),
    "dias_lluvia_media_historica": ("DIAS_LLUVIA_MEDIA_HISTORICA", "Días de lluvia medios 1991-2020", XSD.decimal, "DAY", "días"),
}
# Estación AEMET -> municipio donde está
MUNICIPIO_ESTACION = {"8025": "03014", "8019": "03065"}  # Alicante; aeropuerto (El Altet, Elche)


# ---------------------------------------------------------------------------
# Utilidades
# ---------------------------------------------------------------------------
def leer_csv(ruta, sep=","):
    return pd.read_csv(ruta, sep=sep, dtype=str, encoding="utf-8-sig", keep_default_na=False)


def vacio(valor):
    return valor is None or str(valor).strip() == ""


def decimal(valor):
    """'5.9020000000000001' -> Decimal('5.902'); quita el ruido de coma flotante de los CSV."""
    return Decimal(str(round(float(valor), 3))).normalize()


def propiedad(g, sujeto, prop_id, nombre, valor, referencia=None, unit_code=None, unit_text=None):
    """Añade un schema:PropertyValue al sujeto mediante schema:additionalProperty."""
    pv = BNode()
    g.add((sujeto, SDO.additionalProperty, pv))
    g.add((pv, RDF.type, SDO.PropertyValue))
    g.add((pv, SDO.propertyID, Literal(prop_id)))
    g.add((pv, SDO.name, Literal(nombre, lang="es")))
    g.add((pv, SDO.value, valor))
    if referencia is not None:
        g.add((pv, SDO.valueReference, referencia))
    if unit_code:
        g.add((pv, SDO.unitCode, Literal(unit_code)))
    if unit_text:
        g.add((pv, SDO.unitText, Literal(unit_text)))
    return pv


class Codigos:
    """Traduce un código DGT a su término del vocabulario y avisa de los que no existen."""

    def __init__(self, ruta):
        voc = Graph().parse(ruta)
        self.etiquetas = {str(s): str(o) for s, o in voc.subject_objects(SDO.name)}
        self.desconocidos = {}

    def termino(self, lista, codigo):
        uri = URIRef(f"{VOC}{lista}/{codigo}")
        if str(uri) not in self.etiquetas:
            self.desconocidos.setdefault(lista, set()).add(codigo)
            return None, None
        return uri, self.etiquetas[str(uri)]


# ---------------------------------------------------------------------------
# Construcción del grafo
# ---------------------------------------------------------------------------
def conjuntos_de_datos(g):
    def dataset(clave, nombre, url, organismo, url_organismo, cobertura):
        d = ID["dataset"][clave]
        g.add((d, RDF.type, SDO.Dataset))
        g.add((d, SDO.name, Literal(nombre, lang="es")))
        g.add((d, SDO.url, URIRef(url)))
        g.add((d, SDO.temporalCoverage, Literal(cobertura)))
        org = URIRef(url_organismo)
        g.add((d, SDO.creator, org))
        g.add((org, RDF.type, SDO.GovernmentOrganization))
        g.add((org, SDO.name, Literal(organismo, lang="es")))
        g.add((org, SDO.url, org))

    dgt = "https://www.dgt.es/menusecundario/dgt-en-cifras/dgt-en-cifras-resultados/dgt-en-cifras-detalle/"
    dataset("dgt-2023", "Microdatos de accidentes con víctimas 2023",
            dgt + "Ficheros-microdatos-de-accidentes-con-victimas-2023/",
            "Dirección General de Tráfico", "https://www.dgt.es/", "2023")
    dataset("dgt-2024", "Microdatos de accidentes con víctimas 2024",
            dgt + "Ficheros-de-microdatos-de-accidentes-con-victimas-2024/",
            "Dirección General de Tráfico", "https://www.dgt.es/", "2024")
    dataset("ine-2856", "Cifras oficiales de población de los municipios españoles (tabla 2856)",
            "https://www.ine.es/jaxiT3/Tabla.htm?t=2856",
            "Instituto Nacional de Estadística", "https://www.ine.es/", "2023/2024")
    dataset("aemet-estadisticas", "Estadísticas meteorológicas mensuales por estación",
            "https://www.aemet.es/es/datos_abiertos/estadisticas/estadistica_meteorofenologicas",
            "Agencia Estatal de Meteorología", "https://www.aemet.es/", "2023/2024")
    dataset("aemet-normales", "Valores climatológicos normales 1991-2020",
            "https://www.aemet.es/es/serviciosclimaticos/datosclimatologicos/valoresclimatologicos",
            "Agencia Estatal de Meteorología", "https://www.aemet.es/", "1991/2020")


def territorio(g, ine, wikidata):
    prov = ID["provincia"]["03"]
    g.add((prov, RDF.type, SDO.AdministrativeArea))
    g.add((prov, SDO.identifier, Literal("03")))
    g.add((prov, SDO.name, Literal("Alicante/Alacant", lang="es")))
    g.add((prov, SDO.containedInPlace, WD.Q5720))  # Comunitat Valenciana
    g.add((prov, SDO.sameAs, WD.Q54936))           # provincia de Alicante

    wd = wikidata.set_index("codigo_ine")
    nombres = {}
    for codigo, filas in ine.sort_values("ANYO").groupby("COD_MUNICIPIO"):
        mun = ID["municipio"][codigo]
        nombre = filas.iloc[-1]["MUNICIPIO"]  # nombre oficial del año más reciente
        nombres[codigo] = nombre
        g.add((mun, RDF.type, SDO.City))
        g.add((mun, SDO.identifier, Literal(codigo)))
        g.add((mun, SDO.name, Literal(nombre, lang="es")))
        g.add((mun, SDO.containedInPlace, prov))
        if codigo in wd.index:
            fila = wd.loc[codigo]
            g.add((mun, SDO.sameAs, URIRef(fila["wikidata_uri"])))
            if not vacio(fila["latitud"]):
                geo = BNode()
                g.add((mun, SDO.geo, geo))
                g.add((geo, RDF.type, SDO.GeoCoordinates))
                g.add((geo, SDO.latitude, Literal(fila["latitud"], datatype=XSD.decimal)))
                g.add((geo, SDO.longitude, Literal(fila["longitud"], datatype=XSD.decimal)))

        # Población oficial (padrón a 1 de enero) como una observación por año
        for _, f in filas.iterrows():
            obs = ID["poblacion"][f"{codigo}-{f['ANYO']}"]
            g.add((obs, RDF.type, SDO.Observation))
            g.add((obs, SDO.observationAbout, mun))
            g.add((obs, SDO.observationDate, Literal(f"{f['ANYO']}-01-01", datatype=XSD.date)))
            g.add((obs, SDO.variableMeasured, Literal("POBLACION_TOTAL")))
            g.add((obs, SDO.value, Literal(int(f["POBLACION_TOTAL"]))))
            g.add((obs, SDO.unitText, Literal("habitantes")))
            g.add((obs, SDO.subjectOf, ID["dataset"]["ine-2856"]))
            propiedad(g, obs, "POBLACION_HOMBRES", "Hombres", Literal(int(f["POBLACION_HOMBRES"])), unit_text="habitantes")
            propiedad(g, obs, "POBLACION_MUJERES", "Mujeres", Literal(int(f["POBLACION_MUJERES"])), unit_text="habitantes")
    return nombres


def meteorologia(g, meteo, normales):
    for indicativo, filas in meteo.groupby("indicativo"):
        est = ID["estacion"][indicativo]
        g.add((est, RDF.type, SDO.Place))
        g.add((est, SDO.identifier, Literal(indicativo)))
        g.add((est, SDO.name, Literal(f"Estación AEMET {filas.iloc[0]['estacion']}", lang="es")))
        g.add((est, SDO.containedInPlace, ID["municipio"][MUNICIPIO_ESTACION[indicativo]]))

    def observaciones(tabla, variables, dataset, clave_uri, poner_fecha):
        for _, f in tabla.iterrows():
            obs = clave_uri(f)
            g.add((obs, RDF.type, SDO.Observation))
            g.add((obs, SDO.observationAbout, ID["estacion"][f["indicativo"]]))
            g.add((obs, SDO.subjectOf, ID["dataset"][dataset]))
            poner_fecha(obs, f)
            for columna, (prop_id, nombre, tipo, unit_code, unit_text) in variables.items():
                if not vacio(f[columna]):
                    propiedad(g, obs, prop_id, nombre, Literal(f[columna], datatype=tipo),
                              unit_code=unit_code, unit_text=unit_text)

    # Valores mensuales 2023-2024: se enlazan con los accidentes por año-mes (schema:startDate)
    observaciones(
        meteo, VARIABLES_METEO, "aemet-estadisticas",
        lambda f: ID["meteo"][f"{f['indicativo']}-{f['anio']}-{int(f['mes']):02d}"],
        lambda obs, f: g.add((obs, SDO.observationDate,
                              Literal(f"{f['anio']}-{int(f['mes']):02d}", datatype=XSD.gYearMonth))))

    # Normales climatológicas 1991-2020: referencia para comparar cada mes
    def fecha_normal(obs, f):
        g.add((obs, SDO.observationPeriod, Literal("1991/2020")))
        propiedad(g, obs, "MES", "Mes", Literal(int(f["mes"])))

    observaciones(
        normales, VARIABLES_NORMALES, "aemet-normales",
        lambda f: ID["climatologia"][f"{f['indicativo']}-{int(f['mes']):02d}"],
        fecha_normal)


def accidentes(g, dgt, codigos, nombres):
    carreteras = set()
    for _, f in dgt.iterrows():
        clave = f"{f['ANYO']}-{f['ID_ACCIDENTE']}"
        acc, lugar = ID["accidente"][clave], ID["lugar"][clave]

        # --- Accidente (schema:Event) ---
        g.add((acc, RDF.type, SDO.Event))
        g.add((acc, SDO.additionalType, WD.Q9687))  # accidente de tránsito
        g.add((acc, SDO.identifier, Literal(clave)))
        g.add((acc, SDO.name, Literal(f"Accidente de tráfico con víctimas {clave}", lang="es")))
        g.add((acc, SDO.startDate, Literal(f"{f['ANYO']}-{int(f['MES']):02d}", datatype=XSD.gYearMonth)))
        g.add((acc, SDO.location, lugar))
        g.add((acc, SDO.subjectOf, ID["dataset"][f"dgt-{f['ANYO']}"]))

        dia, enum_dia = DIAS_SEMANA[f["DIA_SEMANA"]]
        propiedad(g, acc, "DIA_SEMANA", "Día de la semana", Literal(dia, lang="es"), enum_dia)
        propiedad(g, acc, "HORA", "Hora", Literal(int(f["HORA"])), unit_code="HUR")
        for columna, (lista, nombre) in CODIGOS_ACCIDENTE.items():
            if not vacio(f[columna]):  # niebla y viento vacíos = no hay; tipo de accidente: 2 sin dato
                termino, etiqueta = codigos.termino(lista, f[columna])
                if termino is not None:
                    propiedad(g, acc, columna, nombre, Literal(etiqueta, lang="es"), termino)
        for columna, (nombre, unidad) in VICTIMAS.items():
            propiedad(g, acc, columna, nombre, Literal(int(f[columna])), unit_text=unidad)

        # --- Lugar (schema:Place) ---
        g.add((lugar, RDF.type, SDO.Place))
        municipio = f["COD_MUNICIPIO"]
        if municipio == "00000":
            g.add((lugar, SDO.containedInPlace, ID["provincia"]["03"]))
            propiedad(g, lugar, "TAMANO_MUNICIPIO", "Tamaño del municipio",
                      Literal("Municipio de menos de 5.000 habitantes", lang="es"))
            sitio = "municipio de menos de 5.000 habitantes"
        else:
            g.add((lugar, SDO.containedInPlace, ID["municipio"][municipio]))
            sitio = nombres[municipio]

        carretera = f["CARRETERA"].strip()
        if carretera and carretera != "No inventariada":
            uri_carretera = ID["carretera"][carretera.replace(" ", "_")]
            carreteras.add((uri_carretera, carretera))
            propiedad(g, lugar, "CARRETERA", "Carretera", Literal(carretera), uri_carretera)
            if not vacio(f["KM"]):
                km = decimal(f["KM"])
                propiedad(g, lugar, "KM", "Punto kilométrico", Literal(km, datatype=XSD.decimal), unit_code="KMT")
                g.add((lugar, SDO.name, Literal(f"{carretera}, km {km}", lang="es")))
            else:
                g.add((lugar, SDO.name, Literal(carretera, lang="es")))
        else:
            g.add((lugar, SDO.name, Literal(f"Vía urbana ({sitio})", lang="es")))

        for columna, (lista, nombre) in CODIGOS_LUGAR.items():
            if not vacio(f[columna]):
                termino, etiqueta = codigos.termino(lista, f[columna])
                if termino is not None:
                    propiedad(g, lugar, columna, nombre, Literal(etiqueta, lang="es"), termino)

    for uri, nombre in carreteras:
        g.add((uri, RDF.type, SDO.Place))
        g.add((uri, SDO.name, Literal(nombre)))
    return len(carreteras)


def enlazar_prefijos(g):
    g.bind("schema", SDO)
    g.bind("wd", WD)
    g.bind("xsd", XSD)
    for nombre, ns in ID.items():
        g.bind(nombre, ns)
    for lista, _ in list(CODIGOS_ACCIDENTE.values()) + list(CODIGOS_LUGAR.values()):
        g.bind(lista, Namespace(f"{VOC}{lista}/"))


def extracto(g, ids):
    """Subgrafo con los accidentes indicados y todo lo que necesitan para entenderse."""
    sub = Graph()
    enlazar_prefijos(sub)
    pendientes = [ID["accidente"][i] for i in ids]
    vistos = set()
    while pendientes:
        recurso = pendientes.pop()
        if recurso in vistos or not isinstance(recurso, URIRef) or (recurso, None, None) not in g:
            continue
        vistos.add(recurso)
        sub += g.cbd(recurso)
        for o in g.cbd(recurso).objects():
            pendientes.append(o)
        # Población de los municipios implicados
        if str(recurso).startswith(str(ID["municipio"])):
            pendientes.extend(g.subjects(SDO.observationAbout, recurso))
    # Meteorología de la estación de Alicante en los meses de los accidentes
    for i in ids:
        mes = g.value(ID["accidente"][i], SDO.startDate)
        for obs in g.subjects(SDO.observationDate, mes):
            if g.value(obs, SDO.observationAbout) == ID["estacion"]["8025"]:
                sub += g.cbd(obs)
                sub += g.cbd(ID["estacion"]["8025"])
                # Procedencia de la observación (dataset AEMET y su organismo)
                ds = g.value(obs, SDO.subjectOf)
                sub += g.cbd(ds)
                sub += g.cbd(g.value(ds, SDO.creator))
    return sub


def main():
    dgt = leer_csv(ENTRADA_DGT)
    ine = leer_csv(ENTRADA_INE, sep=";")
    meteo = leer_csv(ENTRADA_METEO, sep=";")
    normales = leer_csv(ENTRADA_NORMALES, sep=";")
    wikidata = leer_csv(ENTRADA_WIKIDATA)
    codigos = Codigos(VOCABULARIOS)

    g = Graph()
    enlazar_prefijos(g)
    conjuntos_de_datos(g)
    nombres = territorio(g, ine, wikidata)
    meteorologia(g, meteo, normales)
    n_carreteras = accidentes(g, dgt, codigos, nombres)

    print(f"Accidentes: {len(dgt)} | municipios: {len(nombres)} | carreteras: {n_carreteras} | "
          f"observaciones meteo: {len(meteo)} mensuales + {len(normales)} normales")
    if codigos.desconocidos:
        print("AVISO: códigos que no están en el diccionario de la DGT (no se han transformado):")
        for lista, valores in codigos.desconocidos.items():
            print(f"  {lista}: {sorted(valores)}")

    if "--ejemplo" in sys.argv:
        sub = extracto(g, IDS_EJEMPLO)
        cabecera = (
            "# Extracto generado por rdf/scripts/generar_rdf.py --ejemplo\n"
            "# Tres accidentes reales de la provincia de Alicante y los recursos con los que se enlazan:\n"
            "#   2023-1936  A-31 en Alicante, lluvia débil y firme mojado (interurbano)\n"
            "#   2023-99472 calle de Elche, 1 fallecido, de noche con alumbrado (urbano, mortal)\n"
            "#   2024-1715  CV-700 en un municipio de menos de 5.000 hab., de noche sin luz\n"
            "# Fuentes: DGT, INE, AEMET; enlaces a Wikidata (CC0).\n\n")
        SALIDA_EJEMPLO.write_text(cabecera + sub.serialize(format="turtle"), encoding="utf-8")
        print(f"Ejemplo: {len(sub)} tripletas -> {SALIDA_EJEMPLO.relative_to(RAIZ)}")

    SALIDA.parent.mkdir(parents=True, exist_ok=True)
    g.serialize(SALIDA, format="turtle", encoding="utf-8")
    tamano = SALIDA.stat().st_size / 1_000_000
    print(f"Grafo completo: {len(g)} tripletas, {tamano:.1f} MB -> {SALIDA.relative_to(RAIZ)}")


if __name__ == "__main__":
    main()
