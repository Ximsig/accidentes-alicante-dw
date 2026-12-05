# 3.2. Diseño lógico del almacén de datos — Alicante (2023–2024)

> **Estado:** propuesta lógica documentada y contrastada con las cabeceras del repositorio `accidentes-alicante-dw-main.zip` (instantánea del 20-11-2026). Pendiente de validación conjunta con Pentaho e implementación PostgreSQL en el apartado 3.3–3.4.

## 1. Justificación del modelo

Se adopta una **constelación de hechos** que mantiene una estrella principal de siniestralidad (DGT) y hechos complementarios de población municipal (INE) y climatología (AEMET). Las normales meteorológicas del periodo 1991–2020 se almacenan en una cuarta tabla independiente. Cada tabla de hechos conserva su propia granularidad y comparte únicamente las dimensiones compatibles.

| Tabla de hechos | Granularidad | Identificador natural / regla de unicidad | Registros iniciales |
|---|---|---|---:|
| `fact_accidente` | 1 accidente con víctimas | `anio` + `id_accidente_dgt` | 7.645 |
| `fact_poblacion_municipal` | 1 municipio identificado y año | `codigo_ine` + `anio` | 282 |
| `fact_clima_mensual` | 1 estación, año y mes | `indicativo_estacion` + `anio` + `mes` | 48 |
| `fact_normal_climatologica` | 1 estación y mes de referencia 1991–2020 | `indicativo_estacion` + `mes` + `periodo_referencia` | 24 |

No se crean fechas diarias para accidentes, ya que la DGT **no** dispone de día del mes. No se imputa a cada accidente la climatología mensual de una estación. La comparación de accidentes y meteorología se realiza mediante agregaciones compatibles, con la estación identificada explícitamente.

## 2. Dimensiones conformadas

Las siguientes dimensiones se comparten entre distintos procesos, sin atribuir a estos hechos una granularidad superior a la original:

| Dimensión | Clave subrogada (PK) | Clave natural | Atributos de análisis | Hechos que la utilizan |
|---|---|---|---|---|
| `dim_anio` | `id_anio` | `anio` | `anio` | accidentes, población, climatología mensual |
| `dim_mes` | `id_mes` | `numero_mes` | `numero_mes`, `nombre_mes`, `trimestre`, `estacion_anio` | accidentes, climatología mensual, normales |
| `dim_dia_semana` | `id_dia_semana` | `codigo_dgt` | `nombre_dia`, `fin_de_semana` | accidentes |
| `dim_hora` | `id_hora` | `hora` (0–23) | `hora`, `franja_horaria` | accidentes |
| `dim_municipio` | `id_municipio` | `codigo_ine` (si existe) | `nombre_municipio`, `provincia`, `comunidad_autonoma`, `codigo_municipio_dgt`, `es_municipio_agrupado` | accidentes, población |
| `dim_via` | `id_via` | combinación normalizada de atributos de vía | `zona`, `zona_agrupada`, `carretera`, `titularidad_via`, `tipo_via`, `sentido`, `trazado_planta`, `nudo` | accidentes |
| `dim_ambiente` | `id_ambiente` | combinación normalizada de condiciones | `condicion_meteo`, `condicion_niebla`, `condicion_viento`, `condicion_firme`, `condicion_iluminacion`, `visib_restringida_por`, `nivel_circulacion` | accidentes |
| `dim_tipo_accidente` | `id_tipo_accidente` | `codigo_tipo_accidente` | `nombre_tipo_accidente` | accidentes |
| `dim_estacion` | `id_estacion` | `indicativo` AEMET | `nombre_estacion`, `latitud`, `longitud` (opcionales, tras validar el maestro) | climatología mensual, normales |

**Municipio agrupado:** DGT codifica `00000` como «municipio menos de 5000 habitantes». Se representará en `dim_municipio` como fila especial (`es_municipio_agrupado = true`, `codigo_municipio_dgt='00000'`, `codigo_ine = NULL`); no se equipara a un municipio INE, no se le atribuye población y no tiene polígono IGN. Los 141 municipios del INE podrán incluirse aunque algunos no aparezcan individualmente en DGT.

**Valores no especificados:** las categorías `999`, `998`, blanco o campos ausentes se conservarán de acuerdo con el diccionario DGT; en `dim_tipo_accidente` se prevé además una fila «No especificado» para dos accidentes sin tipo codificado.

## 3. Tablas de hechos y medidas

### `fact_accidente`

**Clave primaria:** `id_fact_accidente` (sustituta). **Clave de negocio única:** (`id_anio`, `id_accidente_dgt`).

**Claves foráneas:** `id_anio`, `id_mes`, `id_dia_semana`, `id_hora`, `id_municipio`, `id_via`, `id_ambiente`, `id_tipo_accidente`.

**Atributos de detalle:** `id_accidente_dgt` (ID original DGT), `km` (puede ser NULL).

**Medidas aditivas:** `numero_accidentes` (siempre 1), `total_mu24h`, `total_hg24h`, `total_hl24h`, `total_victimas_24h`, `total_mu30df`, `total_hg30df`, `total_hl30df`, `total_victimas_30df`, `total_vehiculos`.

**Indicadores derivados:** `es_accidente_mortal_24h`, `es_accidente_mortal_30df`, `gravedad_24h`, `gravedad_30df`. Su definición sigue la lesión más grave observada; no usar los dos indicadores de mortalidad como si midieran el mismo horizonte.

Los otros totalizadores DGT de víctimas mortales por modo de transporte y los atributos de prioridad pueden mantenerse en `staging` y ampliarse al almacén si los casos de uso lo requieren; no se eliminan del archivo original.

### `fact_poblacion_municipal`

**PK:** `id_fact_poblacion`. **FK:** `id_municipio`, `id_anio`. **UNIQUE:** (`id_municipio`, `id_anio`). **Medidas:** `poblacion_total`, `poblacion_hombres`, `poblacion_mujeres`.

La población se puede sumar entre municipios del **mismo año**; no debe sumarse entre años. El indicador «accidentes por 10.000 habitantes» se calcula después de agregar ambos numeradores y denominadores al mismo municipio y año. El código DGT `00000` se excluye de ese cálculo por no corresponder a un municipio concreto.

### `fact_clima_mensual`

**PK:** `id_fact_clima`. **FK:** `id_estacion`, `id_anio`, `id_mes`. **UNIQUE:** (`id_estacion`, `id_anio`, `id_mes`). **Medidas:** `precipitacion_mensual_mm`, `temperatura_media_c`, `media_maximas_c`, `media_minimas_c`, `dias_lluvia`, `dias_niebla`, `dias_tormenta`, `humedad_relativa_pct`.

**Datos pendientes de interpretación:** `viento_medio_valor_original` y `precipitacion_diaria_maxima_original` se conservan como texto de origen hasta comprobar unidades y descomponer correctamente valores como `0.4(29)`. `fuente` registra el fichero de procedencia.

La precipitación mensual es sumable entre meses **para una misma estación**; la temperatura media y humedad son no aditivas, por lo que requieren agregación adecuada (p. ej. media ponderada si se dispone de información suficiente). No sumar entre estaciones los milímetros de lluvia como si fueran una precipitación provincial.

### `fact_normal_climatologica`

**PK:** `id_fact_normal`. **FK:** `id_estacion`, `id_mes`. **UNIQUE:** (`id_estacion`, `id_mes`, `periodo_referencia`). **Atributos:** `periodo_referencia='1991-2020'`, `fuente`. **Medidas:** `precipitacion_media_historica_mm`, `temperatura_media_historica_c`, `dias_lluvia_media_historica`.

Se utiliza como referencia para anomalías mensuales por estación. No equivale a observaciones meteorológicas de 2023 ni 2024.

## 4. Relaciones, cardinalidades y restricciones lógicas

- Cada accidente pertenece a **un** año, mes, día de la semana, hora y clasificación de vía, ambiente y tipo de accidente; cada dimensión puede contener múltiples accidentes (relación N:1 de hechos a dimensiones).
- Cada accidente pertenece a una entrada de `dim_municipio`; para DGT `00000` se utiliza la entrada agrupada especial.
- Cada fila de población refiere a un municipio INE identificable y un año. No existe población para la entrada DGT `00000`.
- Cada fila de climatología mensual refiere a una estación AEMET y a un año y mes.
- Cada fila de normal climatológica refiere a una estación AEMET y a un mes, más periodo de referencia.
- Se establecen unicidad natural, no negatividad de recuentos, validación de año/mes/hora y claves foráneas. La discrepancia previamente detectada entre un total de víctimas y sus componentes debe auditarse, no corregirse automáticamente.

## 5. Trazabilidad, transformaciones y filtros

| Destino | Campos fuente comprobados | Regla |
|---|---|---|
| `dim_anio`, `dim_mes` | DGT `ANYO`, `MES`; AEMET `anio`, `mes`; INE `ANYO` | Normalizar a enteros válidos; garantizar claves únicas |
| `dim_dia_semana` | DGT `DIA_SEMANA` | Mapear 1=Lunes a 7=Domingo según diccionario |
| `dim_hora` | DGT `HORA` | Valores 0–23; derivar franja horaria |
| `dim_municipio` | DGT `COD_MUNICIPIO`; INE `COD_MUNICIPIO`, `MUNICIPIO` | Mantener códigos INE de 5 caracteres; gestionar `00000` sin emparejarlo con INE |
| `dim_via` | DGT `ZONA`, `ZONA_AGRUPADA`, `CARRETERA`, `TITULARIDAD_VIA`, `TIPO_VIA`, `SENTIDO_1F`, `TRAZADO_PLANTA`, `NUDO` | Decodificar categorías preservando código original |
| `dim_ambiente` | DGT `CONDICION_METEO`, `CONDICION_NIEBLA`, `CONDICION_VIENTO`, `CONDICION_FIRME`, `CONDICION_ILUMINACION`, `VISIB_RESTRINGIDA_POR`, `CONDICION_NIVEL_CIRCULA` | Separar meteorología del accidente de meteorología mensual AEMET |
| `dim_tipo_accidente` | DGT `TIPO_ACCIDENTE` | Decodificar; fila «No especificado» para ausentes |
| `fact_accidente` | DGT `ID_ACCIDENTE`, `ANYO`, `KM`, `TOTAL_*`, `TOTAL_VEHICULOS` | Filtrar Alicante; obtener FK por búsquedas de dimensiones; validar unicidad |
| `fact_poblacion_municipal` | INE `COD_MUNICIPIO`, `ANYO`, `POBLACION_*` | Comprobar población total = hombres + mujeres |
| `fact_clima_mensual` | AEMET `indicativo`, `anio`, `mes` y métricas | Estación/mes/año, mantener ausencias como NULL |
| `fact_normal_climatologica` | AEMET `indicativo`, `mes` y medias históricas | Asociar referencia 1991–2020 |

## 6. Relaciones con el IGN

Los GeoPackage del IGN (2023 y 2024) están en el repositorio como punteros de Git LFS; al obtener su contenido se podrán añadir geometrías municipales mediante PostGIS o mantener una tabla cartográfica aparte, enlazada por `codigo_ine`. No se incluirán coordenadas puntuales de accidentes que la DGT no publica. La geometría municipal se vincula exclusivamente a municipios identificables.

## 7. Pruebas de aceptación del modelo (datos de partida)

- DGT: 7.645 accidentes; 3.887 en 2023 y 3.758 en 2024.
- Clave (`ANYO`, `ID_ACCIDENTE`) sin duplicados en el CSV actual.
- DGT: 380 accidentes con `COD_MUNICIPIO='00000'` (sin asignación municipal individual).
- DGT: 2 filas sin `TIPO_ACCIDENTE` (usar dimensión «No especificado»).
- INE: 282 filas sin duplicados en (`COD_MUNICIPIO`, `ANYO`); 141 municipios en cada año.
- Los códigos de municipio identificables del CSV DGT están presentes en el CSV INE.
- AEMET mensual: 48 filas, 2 estaciones, sin duplicados en (`indicativo`, `anio`, `mes`); 2 valores ausentes de temperatura media.
- Normales AEMET: 24 filas, sin duplicados en (`indicativo`, `mes`).

Estos controles son de los CSV ya incorporados al repositorio. Deben reproducirse tras ejecutar Pentaho y cargar PostgreSQL; este documento **no implica que el almacén ya esté implementado**.

## 8. Decisiones pendientes con el equipo

1. Confirmar con la persona responsable del ETL las reglas de códigos especiales (`998` y `999`), blancos y combinación de atributos categóricos en dimensiones.
2. Acordar la interpretación definitiva de las variables de viento y máximo de precipitación de AEMET antes de crear columnas numéricas.
3. Definir si se incorpora PostGIS ahora o se reserva la cartografía municipal para visualización.
4. Alinear los nombres de claves subrogadas con el generador de RDF, que actualmente trabaja directamente sobre CSV.

**Rutas previstas en el repositorio:** `docs/diagramas/modelo_logico_alicante.drawio`, `docs/diagramas/modelo_logico_alicante.png`, `docs/diagramas/03_2_diseno_logico.md`.
