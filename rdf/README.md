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
python rdf/scripts/validar_shacl.py           # valida el grafo con las formas SHACL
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

## Validación con SHACL

Las formas están en [`shapes/accidentes_shapes.ttl`](shapes/accidentes_shapes.ttl) y se aplican con `pyshacl` sobre el grafo y los vocabularios de la DGT:

```bash
python rdf/scripts/validar_shacl.py            # grafo completo (unos minutos)
python rdf/scripts/validar_shacl.py --ejemplo  # solo el extracto de ejemplo (instantáneo)
python rdf/scripts/validar_shacl.py --datos rdf/shapes/pruebas/accidente_invalido.ttl
```

| Forma | Qué comprueba |
|---|---|
| `AccidenteShape` | Identificador `año-ID`, fecha año-mes de 2023 o 2024, tipo Wikidata Q9687, un lugar, un dataset DGT y exactamente una vez cada propiedad obligatoria (hora 0–23, día de la semana, fallecidos, heridos, víctimas, vehículos, meteorología, iluminación y firme) |
| `CoherenciaVictimasShape` | Víctimas a 30 días = fallecidos + heridos hospitalizados + no hospitalizados (SHACL-SPARQL) |
| `PropertyValueShape`, `ConteoShape`, `CodigoDGTShape`, `DefinedTermShape` | Cada valor tiene identificador y nombre; los recuentos son enteros ≥ 0; los códigos enlazan con un término del vocabulario DGT |
| `LugarAccidenteShape` | El lugar está en un municipio o, si es de < 5.000 hab., en la provincia; zona, tipo y titularidad de la vía |
| `MunicipioShape`, `CoordenadasAlicanteShape`, `ProvinciaShape` | Código INE `03xxx`, enlace a Wikidata y coordenadas dentro de la provincia |
| `ObservacionShape`, `PoblacionShape` | Cada observación tiene fecha o periodo de referencia, procedencia y, en la población, un entero > 0 en 2023 o 2024 |
| `DatasetShape` | Procedencia: nombre, URL, organismo y periodo |

La falta de `TIPO_ACCIDENTE` es un **aviso** (`sh:Warning`) y no un error, porque la DGT lo deja vacío en algunos accidentes.

El informe se guarda en `salida/validacion/` (`resumen_*.txt` agrupado por mensaje e `informe_*.ttl` en formato SHACL). El fichero `shapes/pruebas/accidente_invalido.ttl` es un accidente inventado con errores a propósito para comprobar que las formas los detectan.
