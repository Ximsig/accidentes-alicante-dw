# Datos semánticos (RDF con schema.org)

| Carpeta | Contenido |
|---|---|
| `consultas/` | Consultas SPARQL: casos de uso sobre el grafo y descarga de Wikidata |
| `mapeos/` | Documento del mapeo, vocabularios de códigos y ejemplo |
| `scripts/` | Descarga, generación y consulta |
| `shapes/` | Formas SHACL para validar las tripletas |
| `salida/` | Tripletas generadas (`accidentes_alicante.ttl`) y resultados de consultas |

## Modelo

El mapeo completo (decisiones, URIs y tablas de correspondencias) está en [`mapeos/mapeo_schema_org.md`](mapeos/mapeo_schema_org.md). En [`mapeos/ejemplo_accidentes.ttl`](mapeos/ejemplo_accidentes.ttl) hay un extracto con tres accidentes reales y todo lo que enlazan.

| Concepto | schema.org |
|---|---|
| Accidente | `schema:Event` + `additionalType` [wd:Q9687](https://www.wikidata.org/wiki/Q9687) |
| Fecha | `schema:startDate` (año-mes; la DGT no publica el día) |
| Lugar del accidente | `schema:Place` |
| Municipio / provincia | `schema:City` / `schema:AdministrativeArea` + `schema:sameAs` (Wikidata) |
| Población (INE) y meteorología mensual (AEMET) | `schema:Observation` |
| Víctimas, hora, condiciones, tipo de vía… | `schema:additionalProperty` → `schema:PropertyValue` |
| Códigos de la DGT | `schema:DefinedTerm` dentro de un `schema:DefinedTermSet` |

## Cómo reproducirlo

Desde la raíz del repositorio, con las dependencias de `requirements.txt` instaladas:

```bash
python rdf/scripts/descargar_wikidata.py      # municipios de Wikidata -> data/external/
python rdf/scripts/generar_vocabularios.py    # códigos de la DGT -> rdf/mapeos/vocabularios.ttl
python rdf/scripts/generar_rdf.py --ejemplo   # grafo completo + extracto de ejemplo
python rdf/scripts/consultar.py               # lanza las consultas de los casos de uso
```

`consultar.py` carga el grafo en un triplestore en memoria (Oxigraph) y muestra los resultados; con `--csv` los guarda también en `rdf/salida/resultados/`.

## Enriquecimiento con Wikidata

Los municipios se enlazan con Wikidata por su **código INE** (propiedad [P772](https://www.wikidata.org/wiki/Property:P772)). La consulta devuelve los 141 municipios de la provincia con su entidad y coordenadas. No filtra por "municipio de España" (P31) a propósito: Elche y Biar tienen otra clasificación en Wikidata y se quedarían fuera.

## Consultas

| Consulta | Pregunta |
|---|---|
| `cu01_accidentes_por_municipio.rq` | Municipios con más accidentes y tasa por 10.000 habitantes (INE) |
| `cu03_gravedad_por_meteorologia.rq` | Accidentes, fallecidos y % de mortales según la meteorología registrada por la DGT |
| `cu04_zona_e_iluminacion.rq` | Accidentes y fallecidos por zona (urbana/interurbana) e iluminación |
| `accidentes_y_lluvia_por_mes.rq` | Accidentes de cada mes frente a la lluvia de AEMET y la normal 1991-2020 |
