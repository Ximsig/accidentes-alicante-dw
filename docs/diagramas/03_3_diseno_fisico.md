# Apartado 3.3 — Diseño físico e implementación del almacén en PostgreSQL

**Proyecto:** Accidentes con víctimas, provincia de Alicante (2023–2024)  
**SGBD de desarrollo y pruebas:** PostgreSQL 18 (administrado con pgAdmin 4)  
**Base de datos local:** `accidentes_alicante`  
**Scripts:** directorio `sql/` (véase su [`README.md`](../../sql/README.md))

> Este documento describe el modelo SQL **implementado y probado localmente**, no únicamente un diseño propuesto. Los objetos son creados por los scripts versionados; no se distribuye una copia de la base de datos local en Git.

## 1. Organización física

Se separan dos esquemas PostgreSQL:

- **`staging`**: área de aterrizaje de los CSV. Se definen columnas `TEXT` para preservar códigos de origen, blancos y formatos antes de validar o transformar.
- **`dw`**: almacén dimensional con claves subrogadas, integridad referencial e índices de consulta.

La base `accidentes_alicante` **se crea previamente** en PostgreSQL. `01_crear_esquema.sql` solo crea `staging` y `dw`; no ejecuta `CREATE DATABASE`.

### Objetos en staging

| Objeto | Finalidad | Script de creación |
|---|---|---|
| `staging.ine_poblacion_raw` | CSV de población 2023–2024 (6 columnas `TEXT`) | `02c_crear_staging_ine.sql` |
| `staging.aemet_mensual_raw` | Observaciones mensuales AEMET (`TEXT`) | `02e_crear_staging_aemet.sql` |
| `staging.aemet_normales_raw` | Normales mensuales 1991–2020 (`TEXT`) | `02e_crear_staging_aemet.sql` |
| `staging.dgt_accidentes_raw` | 73 columnas del CSV unificado DGT (`TEXT`) | `02g_crear_staging_dgt.sql` |
| `staging.v_dgt_accidentes_normalizados` | Vista de conversión y normalización de campos DGT | `02g_crear_staging_dgt.sql` |

Las importaciones de CSV se realizan mediante pgAdmin o la herramienta ETL; los scripts de creación de `staging` **no importan archivos por sí mismos**.

## 2. Tablas dimensionales (`dw`)

Las claves `id_*` son **sustitutas** y se generan con `GENERATED ALWAYS AS IDENTITY`.

| Tabla | PK | Clave de negocio / información relevante |
|---|---|---|
| `dim_anio` | `id_anio SMALLINT` | `anio SMALLINT UNIQUE`, control 2000–2100 |
| `dim_mes` | `id_mes SMALLINT` | `numero_mes SMALLINT UNIQUE`, nombre, trimestre, estación |
| `dim_dia_semana` | `id_dia_semana SMALLINT` | `numero_dia SMALLINT UNIQUE`, nombre, `fin_semana` |
| `dim_hora` | `id_hora SMALLINT` | `hora SMALLINT UNIQUE` (0–23), `franja_horaria` |
| `dim_municipio` | `id_municipio INTEGER` | `codigo_ine CHAR(5) UNIQUE` (nullable), `codigo_municipio_dgt CHAR(5) UNIQUE`, nombre y marcador `es_municipio_agrupado` |
| `dim_via` | `id_via INTEGER` | Combinación de zona, zona agrupada, carretera, titularidad, tipo, sentido, trazado y nudo |
| `dim_ambiente` | `id_ambiente INTEGER` | Combinación de meteorología DGT, niebla, viento, firme, iluminación, visibilidad y nivel de circulación |
| `dim_tipo_accidente` | `id_tipo_accidente INTEGER` | `codigo_tipo_accidente VARCHAR(10) UNIQUE`, nombre y valor `SIN_DATO` |
| `dim_estacion` | `id_estacion INTEGER` | `indicativo VARCHAR(10) UNIQUE`, nombre y coordenadas numéricas opcionales |

Para `dim_via` y `dim_ambiente` se utiliza `UNIQUE NULLS NOT DISTINCT` (PostgreSQL 15 o posterior). Así, dos combinaciones idénticas con atributos `NULL` no generan categorías duplicadas. Las coordenadas de estación son opcionales hasta verificar su referencia oficial.

## 3. Tablas de hechos y granularidad

### `dw.fact_accidente`

- **Grano:** un siniestro DGT, identificado por `(id_anio, id_accidente_dgt)`; `id_fact_accidente BIGINT IDENTITY` como PK.
- **Ocho FK:** `id_anio`, `id_mes`, `id_dia_semana`, `id_hora`, `id_municipio`, `id_via`, `id_ambiente`, `id_tipo_accidente`.
- **Medidas:** `numero_accidentes=1`, `total_mu24h`, `total_hg24h`, `total_hl24h`, `total_victimas_24h`, `total_mu30df`, `total_hg30df`, `total_hl30df`, `total_victimas_30df`, `total_vehiculos`.
- **Atributo descriptivo:** `km NUMERIC(10,3)` cuando exista, `fecha_carga TIMESTAMPTZ`.
- **Columnas calculadas (`GENERATED ALWAYS AS ... STORED`):** `es_accidente_mortal_24h`, `es_accidente_mortal_30df`, `gravedad_24h`, `gravedad_30df`. Pentaho **no debe insertar** valores en estas columnas.
- **Restricciones:** unicidad de la clave de negocio, medida unitaria, número de víctimas no negativo y total de víctimas al menos 1, vehículos no negativos, km no negativo o nulo.

**Control de calidad:** no se impone la igualdad `total_victimas_24h = fallecidos+graves+leves`, porque el accidente DGT `2023/5118` presenta una discrepancia real. Los valores originales se conservan para auditoría.

### `dw.fact_poblacion_municipal`

- **Grano:** municipio INE identificable y año; `id_fact_poblacion BIGINT IDENTITY`.
- **Dos FK:** `id_municipio`, `id_anio`.
- **UNIQUE:** `(id_municipio, id_anio)`.
- **Medidas:** `poblacion_total`, `poblacion_hombres`, `poblacion_mujeres`, enteros no negativos, `poblacion_total = hombres + mujeres`.
- El municipio DGT agrupado `00000` **no tiene** hecho de población.

### `dw.fact_clima_mensual`

- **Grano:** estación AEMET, año, mes; `id_fact_clima BIGINT IDENTITY`.
- **Tres FK:** `id_estacion`, `id_anio`, `id_mes`.
- **UNIQUE:** `(id_estacion, id_anio, id_mes)`.
- **Medidas:** precipitación mensual (mm), temperatura media, media de máximas, media de mínimas, días de lluvia/niebla/tormenta y humedad relativa.
- Los campos de viento medio y precipitación diaria máxima se conservan como texto de origen cuando no se ha validado su interpretación numérica.
- Se preservan valores no disponibles como **`NULL`**, no como cero.

### `dw.fact_normal_climatologica`

- **Grano:** estación, mes, periodo histórico; `id_fact_normal BIGINT IDENTITY`.
- **Dos FK:** `id_estacion`, `id_mes`.
- **UNIQUE:** `(id_estacion, id_mes, periodo_referencia)`.
- **Periodo:** `1991-2020`.
- **Medidas:** precipitación media histórica, temperatura media histórica y media histórica de días de lluvia.

## 4. Integridad referencial e índices

`04_restricciones.sql` crea **15 claves foráneas**, con `ON UPDATE RESTRICT ON DELETE RESTRICT`:

| Tabla de hechos | FK | Cantidad |
|---|---|---:|
| `fact_accidente` | año, mes, día de semana, hora, municipio, vía, ambiente, tipo | 8 |
| `fact_poblacion_municipal` | municipio, año | 2 |
| `fact_clima_mensual` | estación, año, mes | 3 |
| `fact_normal_climatologica` | estación, mes | 2 |
| **Total** | | **15** |

El mismo script crea **9 índices secundarios**, además de los índices automáticos asociados a PK/UNIQUE:

- `idx_fact_accidente_anio_mes`
- `idx_fact_accidente_municipio_anio`
- `idx_fact_accidente_via`
- `idx_fact_accidente_ambiente`
- `idx_fact_accidente_tipo`
- `idx_fact_accidente_dia_hora`
- `idx_fact_poblacion_anio`
- `idx_fact_clima_anio_mes`
- `idx_fact_normales_mes`

Los tipos empleados incluyen `SMALLINT` para categorías temporales, `INTEGER` para claves y contadores, `BIGINT` en PK de hechos, `CHAR(5)` para códigos municipales preservando ceros a la izquierda, `VARCHAR`/`TEXT` para descripciones, `NUMERIC` para medidas decimales, `BOOLEAN` para indicadores y `TIMESTAMPTZ` para fecha de carga.

## 5. Implementación, cargas y reproducibilidad

**Secuencia de creación física:**

1. Crear manualmente la base de datos `accidentes_alicante` y conectarse a ella.
2. `01_crear_esquema.sql` → `02_dimensiones.sql` → `03_hechos.sql` → `04_restricciones.sql`.
3. Cargar calendario con `02b_cargar_dimensiones_temporales.sql`.
4. Crear tablas `staging` e importar los CSV de INE, AEMET y DGT (sus separadores difieren).
5. Aplicar `02d_cargar_municipios_y_poblacion.sql`, `02f_cargar_aemet.sql` y `02h_cargar_dgt.sql`, respectivamente, tras cada importación.
6. Ejecutar validaciones `05_validacion.sql`, `05b_prueba_integridad_rollback.sql` y `05c_validacion_postcarga.sql`; consultar CU01–CU06 y ampliación CU03 con `06*`.

El procedimiento detallado, los archivos CSV concretos, los separadores y los recuentos se mantienen en [`sql/README.md`](../../sql/README.md).

Los scripts `02d`, `02f` y `02h` funcionan como **cargas SQL de referencia** para comprobar el almacén. En el apartado 4, la persona encargada de **Pentaho** debe reproducir y documentar las transformaciones y el orden correcto de inserción (dimensiones antes de hechos) sobre el mismo esquema, sin insertar las columnas generadas.

## 6. Pruebas realizadas y resultados observados

Los siguientes recuentos proceden de las ejecuciones en la instalación local del proyecto (Alicante 2023–2024):

| Tabla | Filas verificadas |
|---|---:|
| `dw.fact_accidente` | 7.645 (3.887 en 2023; 3.758 en 2024) |
| `dw.fact_poblacion_municipal` | 282 |
| `dw.fact_clima_mensual` | 48 |
| `dw.fact_normal_climatologica` | 24 |
| `dw.dim_municipio` | 142 (141 identificables + 1 agrupado) |
| `dw.dim_via` | 1.327 |
| `dw.dim_ambiente` | 495 |
| `dw.dim_tipo_accidente` | 21 |
| `dw.dim_estacion` | 2 |

- Origen y destino DGT coinciden por año: **diferencia 0** en 2023 y 2024.
- No se detectaron duplicados de `(año, id_accidente_dgt)` en el hecho.
- Los totales de fallecidos a 24 h y 30 días y de vehículos coinciden entre origen y destino, para ambos años.
- El recuento de municipios agrupados es **380 accidentes**; se conserva sin atribución a un municipio identificable.
- Se preservó una discrepancia del accidente `2023/5118` en el total de víctimas a 24 h y dos meses sin temperatura media AEMET (además de días de lluvia ausentes en la estación 8025).
- `05b_prueba_integridad_rollback.sql` probó inserciones y restricciones de forma reversible; su `ROLLBACK` no conserva filas de prueba, aunque los contadores de identidad pueden avanzar.

**Evidencia analítica:** CU01–CU06 y CU03 ampliado se ejecutaron sobre el DW. Las conclusiones son descriptivas; por ejemplo, en 2024 hubo 3.758 accidentes (−3,32 % respecto a 2023) y 67 fallecidos a 30 días (frente a 60 en 2023).

## 7. Alcance y límites

- Los accidentes no contienen fecha completa ni coordenada puntual; no pueden emparejarse con observaciones meteorológicas diarias ni localizarse en un punto exacto.
- Las estaciones AEMET `8019` y `8025` no representan automáticamente toda la provincia. No se asigna una estación por accidente.
- Las tasas de accidentes por residentes no son tasas de riesgo vial por exposición al tráfico.
- No se ha implementado una tabla geoespacial IGN/PostGIS dentro de los 13 objetos `dw`. Una posible ampliación requeriría procesar y validar las geometrías de municipio, manteniendo el enlace por `codigo_ine`.
- La repetición de importaciones CSV **no sobrescribe** tablas `staging`: se insertan nuevas filas. Para recargar un origen, vaciar *solo* su tabla `staging` correspondiente antes de reimportar, comprobando que no hay datos que deban conservarse.

## 8. Recursos complementarios

- Conceptual: [`03_1_diseno_conceptual.md`](03_1_diseno_conceptual.md).
- Lógico: [`03_2_diseno_logico.md`](03_2_diseno_logico.md), `modelo_logico_alicante.drawio` y `modelo_logico_alicante.png`.
- Código DDL: [`01_crear_esquema.sql`](../../sql/01_crear_esquema.sql), [`02_dimensiones.sql`](../../sql/02_dimensiones.sql), [`03_hechos.sql`](../../sql/03_hechos.sql), [`04_restricciones.sql`](../../sql/04_restricciones.sql).
- Reproducción y ETL: [`sql/README.md`](../../sql/README.md).
