# Mapeo de los datos a RDF con schema.org

Este documento define cómo se representan los datos del proyecto (accidentes de la DGT, población del INE y meteorología de AEMET) como tripletas RDF usando el vocabulario [schema.org](https://schema.org/), y cómo se enlazan con Wikidata. Es la base del apartado 5 de la memoria.

| Archivo | Contenido |
|---|---|
| `mapeo_schema_org.md` | Este documento: decisiones y tablas de correspondencias |
| `vocabularios.ttl` | Listas de códigos de la DGT en RDF (`rdf/scripts/generar_vocabularios.py`) |
| `ejemplo_accidentes.ttl` | Extracto con tres accidentes reales y todo lo que enlazan (`rdf/scripts/generar_rdf.py --ejemplo`) |
| `../salida/accidentes_alicante.ttl` | Grafo completo (`rdf/scripts/generar_rdf.py`) |

---

## 1. Datos de partida

| Fuente | Archivo (en `data/`) | Contenido |
|---|---|---|
| DGT | `processed/DGT_PROCESADO_ALICANTE_ACCIDENTES_UNIFICADOS_2023_2024.csv` | 7.645 accidentes con víctimas en la provincia (3.887 en 2023 y 3.758 en 2024), 73 columnas |
| INE | `processed/INE_PROCESADO_ALICANTE_POBLACION_MUNICIPIOS_2023_2024.csv` | Población oficial de los 141 municipios a 1 de enero de 2023 y 2024 |
| AEMET | `processed/AEMET_PROCESADO_ALICANTE_METEO_MENSUAL_ESTACIONES_2023_2024.csv` | Valores mensuales de las estaciones 8025 (Alicante) y 8019 (Alicante-Elche/Aeropuerto) |
| AEMET | `processed/AEMET_PROCESADO_ALICANTE_NORMALES_CLIMATICAS_1991_2020.csv` | Valores normales de cada mes en esas dos estaciones |
| Wikidata | `external/wikidata_municipios_alicante.csv` | Entidad de Wikidata y coordenadas de cada municipio |
| DGT | `../docs/fuentes/DGT_REFERENCIA_DICCIONARIO_VARIABLES_ACCIDENTES.xlsx` | Significado de cada código |

Características de los datos que condicionan el modelo:

| Característica | Consecuencia en el RDF |
|---|---|
| `ID_ACCIDENTE` se reinicia cada año | El identificador es `ANYO-ID_ACCIDENTE`, p. ej. `2023-1936` |
| La DGT no publica el día del mes, solo `ANYO`, `MES`, `DIA_SEMANA` y `HORA` | La fecha tiene precisión de mes (`xsd:gYearMonth`); la meteorología de AEMET se enlaza **por mes**, nunca como el tiempo exacto del accidente |
| `COD_MUNICIPIO` solo se informa en municipios de 5.000 habitantes o más; el resto vale `00000` (380 accidentes, un 5 %) | Esos accidentes se enlazan con la provincia y no se les asigna población |
| No hay coordenadas del accidente | La geolocalización llega a nivel de municipio (coordenadas de Wikidata) |
| Las variables categóricas son códigos numéricos | Cada lista de códigos se convierte en un vocabulario controlado (`schema:DefinedTermSet`) |
| El punto kilométrico trae ruido de coma flotante (`5.9020000000000001`) | Se redondea a 3 decimales (metros) |

---

## 2. Espacio de nombres

Base de las URIs propias: `https://ximsig.github.io/accidentes-alicante-dw/`

| Recurso | Patrón de URI | Ejemplo |
|---|---|---|
| Accidente | `id/accidente/{ANYO}-{ID_ACCIDENTE}` | `id/accidente/2023-1936` |
| Lugar del accidente | `id/lugar/{ANYO}-{ID_ACCIDENTE}` | `id/lugar/2023-1936` |
| Municipio | `id/municipio/{código INE}` | `id/municipio/03014` |
| Provincia | `id/provincia/{código}` | `id/provincia/03` |
| Carretera | `id/carretera/{denominación}` | `id/carretera/A-31` |
| Población de un municipio en un año | `id/poblacion/{código INE}-{año}` | `id/poblacion/03014-2024` |
| Estación meteorológica | `id/estacion/{indicativo AEMET}` | `id/estacion/8025` |
| Meteorología mensual | `id/meteo/{indicativo}-{año}-{mes}` | `id/meteo/8025-2023-03` |
| Normal climatológica de un mes | `id/climatologia/{indicativo}-{mes}` | `id/climatologia/8025-03` |
| Conjunto de datos | `id/dataset/{fuente}` | `id/dataset/dgt-2023` |
| Lista de códigos | `voc/{lista}` | `voc/condicion-meteo` |
| Término de una lista | `voc/{lista}/{código}` | `voc/condicion-meteo/3` |

Se usa el dominio de GitHub Pages del repositorio para que, si se activa Pages, las URIs puedan llegar a resolverse.

---

## 3. Modelo

```mermaid
flowchart LR
    A["Accidente<br/><b>schema:Event</b>"] -- schema:location --> L["Lugar<br/><b>schema:Place</b>"]
    A -- schema:subjectOf --> D["Fuente<br/><b>schema:Dataset</b>"]
    A -- schema:additionalType --> Q9687["wd:Q9687<br/>accidente de tránsito"]
    A -- schema:additionalProperty --> PV1["Hora, día, meteo, iluminación,<br/>firme, víctimas…<br/><b>schema:PropertyValue</b>"]
    L -- schema:containedInPlace --> M["Municipio<br/><b>schema:City</b>"]
    L -- schema:additionalProperty --> PV2["Carretera, km, zona,<br/>tipo y titularidad de vía"]
    M -- schema:containedInPlace --> P["Provincia<br/><b>schema:AdministrativeArea</b>"]
    M -- schema:sameAs --> WM["Wikidata"]
    POB["Población INE<br/><b>schema:Observation</b>"] -- schema:observationAbout --> M
    E["Estación AEMET<br/><b>schema:Place</b>"] -- schema:containedInPlace --> M
    MET["Meteo mensual<br/><b>schema:Observation</b>"] -- schema:observationAbout --> E
    NOR["Normal 1991-2020<br/><b>schema:Observation</b>"] -- schema:observationAbout --> E
    MET -. "mismo año-mes que schema:startDate" .- A
    PV1 -- schema:valueReference --> T["Término<br/><b>schema:DefinedTerm</b>"]
    T -- schema:inDefinedTermSet --> TS["Lista de códigos<br/><b>schema:DefinedTermSet</b>"]
```

### Por qué estas clases

- **`schema:Event` para el accidente.** schema.org no tiene una clase "accidente de tráfico". Un accidente es algo que ocurre en un momento y un lugar, que es justo lo que modela `Event` (`startDate` + `location`). Para precisar el tipo de evento se añade `schema:additionalType` con el concepto de Wikidata [Q9687 (accidente de tránsito)](https://www.wikidata.org/wiki/Q9687).
- **Accidente y lugar separados.** Las características de la vía describen *dónde* ocurrió y van en el `schema:Place`. Las condiciones del momento (meteorología, luz, firme) y las víctimas describen *el suceso* y van en el `schema:Event`. Refleja la separación entre hechos y dimensiones del almacén.
- **`schema:PropertyValue` para los atributos.** schema.org no tiene propiedades para "condición meteorológica", "fallecidos" o "tipo de vía". `additionalProperty` + `PropertyValue` es su mecanismo para estos casos. `propertyID` guarda el nombre original de la columna, lo que da trazabilidad con la fuente.
- **`schema:DefinedTerm` para los códigos.** Cada valor codificado apunta (`valueReference`) a un término de un vocabulario generado a partir del diccionario oficial de la DGT. Se puede consultar por código o por texto, y el significado queda dentro del propio grafo.
- **`schema:Observation` para población y meteorología.** Son medidas de una variable sobre algo (un municipio, una estación) en una fecha, que es lo que modela `Observation` (`observationAbout` + `observationDate`). Así la población queda ligada a su año y la meteorología a su mes, en vez de pegarse como atributos fijos.
- **Meteorología enlazada por mes, no por accidente.** Como no hay día exacto, asignar a cada accidente los datos de AEMET sería inventar una precisión que no existe. Cada observación mensual tiene la misma fecha (`2023-03`) que los accidentes de ese mes, y la consulta los une por ese valor.
- **Días de la semana con la enumeración de schema.org** (`schema:Monday`…`schema:Sunday`), que ya existe.

---

## 4. Tablas de correspondencias

Las columnas del CSV procesado de la DGT conservan los nombres originales de la DGT.

### Accidente (`schema:Event`)

| Columna | Propiedad | Valor | Notas |
|---|---|---|---|
| `ANYO`, `ID_ACCIDENTE` | URI + `schema:identifier` | `"2023-1936"` | |
| — | `schema:additionalType` | `wd:Q9687` | Constante |
| — | `schema:name` | `"Accidente de tráfico con víctimas 2023-1936"@es` | Generado |
| `ANYO`, `MES` | `schema:startDate` | `"2023-03"^^xsd:gYearMonth` | |
| `ANYO` | `schema:subjectOf` | `dataset:dgt-2023` | Procedencia |
| `DIA_SEMANA` | `additionalProperty` → `valueReference` | `schema:Saturday` | 1 = lunes … 7 = domingo |
| `HORA` | `additionalProperty` | `12`, `unitCode "HUR"` | |
| `TIPO_ACCIDENTE` | `additionalProperty` → `valueReference` | `tipo-accidente:10` | 2 sin dato: se omite |
| `CONDICION_METEO` | `additionalProperty` → `valueReference` | `condicion-meteo:3` | CU03 |
| `CONDICION_ILUMINACION` | `additionalProperty` → `valueReference` | `condicion-iluminacion:1` | CU04 |
| `CONDICION_FIRME` | `additionalProperty` → `valueReference` | `condicion-firme:3` | |
| `CONDICION_NIEBLA` | `additionalProperty` → `valueReference` | `condicion-niebla:1` | Solo si hay niebla |
| `CONDICION_VIENTO` | `additionalProperty` → `valueReference` | `condicion-viento:1` | Solo si hay viento fuerte |
| `TOTAL_MU30DF` | `additionalProperty` | entero, `unitText "personas"` | Fallecidos a 30 días |
| `TOTAL_HG30DF` | `additionalProperty` | entero, `unitText "personas"` | Heridos hospitalizados a 30 días |
| `TOTAL_HL30DF` | `additionalProperty` | entero, `unitText "personas"` | Heridos no hospitalizados a 30 días |
| `TOTAL_VICTIMAS_30DF` | `additionalProperty` | entero, `unitText "personas"` | |
| `TOTAL_VEHICULOS` | `additionalProperty` | entero, `unitText "vehículos"` | |

Se usan los totales **a 30 días** porque son los oficiales según la Orden INT/2223/2014.

### Lugar (`schema:Place`)

| Columna | Propiedad | Valor | Notas |
|---|---|---|---|
| `COD_MUNICIPIO` | `schema:containedInPlace` | `municipio:03014` | Si vale `00000`, apunta a `provincia:03` |
| `COD_MUNICIPIO = 00000` | `additionalProperty` `TAMANO_MUNICIPIO` | `"Municipio de menos de 5.000 habitantes"` | |
| `CARRETERA` | `additionalProperty` → `valueReference` | `carretera:A-31` | Se omite si vale `No inventariada` |
| `KM` | `additionalProperty` | decimal, `unitCode "KMT"` | Solo en vías inventariadas |
| `CARRETERA`, `KM` | `schema:name` | `"A-31, km 238.8"` | Si no está inventariada: `"Vía urbana ({municipio})"` |
| `ZONA_AGRUPADA` | `additionalProperty` → `valueReference` | `zona-agrupada:1` | CU04 |
| `ZONA` | `additionalProperty` → `valueReference` | `zona:1` | |
| `TIPO_VIA` | `additionalProperty` → `valueReference` | `tipo-via:3` | |
| `TITULARIDAD_VIA` | `additionalProperty` → `valueReference` | `titularidad-via:1` | |

### Municipio (`schema:City`) y provincia (`schema:AdministrativeArea`)

Se crean los 141 municipios de la provincia, tengan accidentes o no.

| Dato | Propiedad | Origen |
|---|---|---|
| Código INE | URI + `schema:identifier` | INE (`COD_MUNICIPIO`) |
| Nombre oficial | `schema:name` | INE (`MUNICIPIO`, año más reciente) |
| Provincia | `schema:containedInPlace` | `provincia:03` |
| Entidad en Wikidata | `schema:sameAs` | Wikidata, por el código INE ([P772](https://www.wikidata.org/wiki/Property:P772)) |
| Coordenadas | `schema:geo` → `schema:GeoCoordinates` | Wikidata (P625) |
| Provincia en Wikidata | `schema:sameAs` | `wd:Q54936` |
| Comunidad autónoma | `schema:containedInPlace` (de la provincia) | `wd:Q5720` |

### Población (`schema:Observation`), una por municipio y año

| Columna INE | Propiedad | Valor |
|---|---|---|
| `COD_MUNICIPIO` | `schema:observationAbout` | `municipio:03014` |
| `ANYO` | `schema:observationDate` | `"2024-01-01"^^xsd:date` (padrón a 1 de enero) |
| — | `schema:variableMeasured` | `"POBLACION_TOTAL"` |
| `POBLACION_TOTAL` | `schema:value` + `unitText "habitantes"` | entero |
| `POBLACION_HOMBRES`, `POBLACION_MUJERES` | `additionalProperty` | entero |

### Estación (`schema:Place`) y meteorología mensual (`schema:Observation`)

| Columna AEMET | Propiedad | Notas |
|---|---|---|
| `indicativo`, `estacion` | URI, `schema:identifier`, `schema:name` de la estación | 8025 está en Alicante; 8019 (aeropuerto, El Altet) en Elche |
| `anio`, `mes` | `schema:observationDate` `"2023-03"^^xsd:gYearMonth` | Mismo formato que `startDate` del accidente |
| `precipitacion_mensual_mm` | `additionalProperty` `PRECIPITACION_MENSUAL`, `unitCode "MMT"` | |
| `temperatura_media_c`, `media_maximas_c`, `media_minimas_c` | `additionalProperty` `TEMPERATURA_*`, `unitCode "CEL"` | |
| `dias_lluvia`, `dias_niebla`, `dias_tormenta` | `additionalProperty` `DIAS_*`, `unitCode "DAY"` | |
| `humedad_relativa_pct` | `additionalProperty` `HUMEDAD_RELATIVA`, `unitCode "P1"` | |

Las celdas vacías (algunos meses no tienen temperatura o días de lluvia) no generan propiedad. `viento_medio_valor_original` y `precipitacion_diaria_maxima_original` no se transforman porque vienen sin normalizar (unidad sin documentar y valor con el día entre paréntesis, p. ej. `0.4(29)`).

### Normales climatológicas (`schema:Observation`)

Una por estación y mes: `schema:observationAbout` la estación, `schema:observationPeriod "1991/2020"`, `additionalProperty` `MES` y las medias históricas de precipitación, temperatura y días de lluvia. Sirven para saber si un mes fue más lluvioso de lo normal.

---

## 5. Columnas de la DGT que no se transforman

| Columnas | Motivo |
|---|---|
| `COD_PROVINCIA` | Siempre es 03; se representa con el recurso `provincia:03` |
| `ISLA` | No aplica en Alicante |
| `TOTAL_*24H` | Duplican los totales a 30 días, que son los oficiales |
| `TOT_*_MU24H`, `TOT_*_MU30DF` (fallecidos por tipo de vehículo) | No responden a ningún caso de uso |
| `SENTIDO_1F`, `NUDO`, `NUDO_INFO`, `CARRETERA_CRUCE`, `TRAZADO_PLANTA`, `ACERA` | Detalle de la vía que no usa ningún caso de uso |
| `PRIORI_*` (13 columnas) | Señalización de prioridad; fuera del alcance |
| `CONDICION_NIVEL_CIRCULA`, `VISIB_RESTRINGIDA_POR` | Fuera del alcance |

Si algún caso de uso las necesita, se añaden con el mismo patrón `PropertyValue` + `DefinedTerm`.

---

## 6. Resultado

`python rdf/scripts/generar_rdf.py` produce **811.796 tripletas** (30,8 MB en Turtle):

| Recurso | Cantidad |
|---|---|
| Accidentes (y sus lugares) | 7.645 |
| Municipios | 141 (todos enlazados con Wikidata) |
| Observaciones de población | 282 |
| Carreteras | 269 |
| Estaciones / observaciones mensuales / normales | 2 / 48 / 24 |
| Términos de vocabulario (`vocabularios.ttl`) | 74 en 10 listas |

Comprobaciones hechas: todos los códigos de los datos existen en el diccionario de la DGT, y el número de accidentes (7.645) y de fallecidos a 30 días (127) del grafo coincide con el CSV.

Las consultas de `rdf/consultas/` responden a los casos de uso y se lanzan con `python rdf/scripts/consultar.py`.

---

## 7. Pendiente

- **Almacén de datos:** cuando el ETL de Pentaho cargue el almacén, cambiar la entrada del script del CSV a la base de datos (o a la exportación de la tabla de hechos), manteniendo los mismos nombres de columna.
- ~~**Validación con SHACL** en `rdf/shapes/`~~: hecha, ver `rdf/README.md`.
