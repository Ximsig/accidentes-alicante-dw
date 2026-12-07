# Scripts SQL del almacén de accidentes de Alicante

**Proyecto APD — Alicante 2023–2024.** Implementación probada localmente con **PostgreSQL 18** y **pgAdmin 4**.

Este directorio contiene el **DDL del almacén dimensional** (`dw`), tablas de recepción (`staging`), cargas SQL de referencia para DGT/INE/AEMET, pruebas de integridad, validaciones y consultas de los casos de uso.

> **Importante:** `01_crear_esquema.sql` **no crea la base de datos**. Antes de empezar, crear `accidentes_alicante` en PostgreSQL y conectar pgAdmin/`psql` a esa base. Los CSV tampoco se importan automáticamente mediante los scripts `02c`, `02e` ni `02g`.

## 1. Orden de ejecución completo

| Paso | Script / acción | Requisitos y resultado |
|---:|---|---|
| 0 | **Crear la base de datos `accidentes_alicante`** | En pgAdmin o con `CREATE DATABASE`, conectado previamente a otra BD |
| 1 | `01_crear_esquema.sql` | Crea los esquemas `staging` y `dw` |
| 2 | `02_dimensiones.sql` | Crea **9 dimensiones** en `dw` |
| 3 | `03_hechos.sql` | Crea **4 tablas de hechos** en `dw` |
| 4 | `04_restricciones.sql` | Añade **15 claves foráneas** y **9 índices secundarios** |
| 5 | `02b_cargar_dimensiones_temporales.sql` | Carga años 2023–2024, 12 meses, 7 días de semana y 24 horas |
| 6 | `02c_crear_staging_ine.sql` | Crea `staging.ine_poblacion_raw` |
| 7 | **Importar CSV INE** | 282 filas en `staging.ine_poblacion_raw` |
| 8 | `02d_cargar_municipios_y_poblacion.sql` | Carga 141 municipios + agrupado `00000` y 282 hechos de población |
| 9 | `02e_crear_staging_aemet.sql` | Crea `staging.aemet_mensual_raw` y `staging.aemet_normales_raw` |
| 10 | **Importar los 2 CSV AEMET** | 48 filas mensuales + 24 normales históricas |
| 11 | `02f_cargar_aemet.sql` | Carga 2 estaciones, 48 hechos mensuales y 24 normales |
| 12 | `02g_crear_staging_dgt.sql` | Crea `staging.dgt_accidentes_raw` y la vista de normalización DGT |
| 13 | **Importar CSV DGT unificado** | 7.645 filas: 3.887 (2023), 3.758 (2024) |
| 14 | `02h_cargar_dgt.sql` | Carga `dim_via`, `dim_ambiente`, `dim_tipo_accidente` y `fact_accidente` |
| 15 | `05_validacion.sql` | Consulta de estructura y relaciones; **solo lectura** |
| 16 | `05b_prueba_integridad_rollback.sql` | Prueba transaccional reversible: inserta registros sintéticos y termina en `ROLLBACK` |
| 17 | `05c_validacion_postcarga.sql` | Compara los hechos con las fuentes, duplicados, municipios y medidas; **solo lectura** |
| 18 | `06_consultas_casos_uso.sql` | Consultas **CU01–CU06**; **solo lectura** |
| 19 | `06b_ampliacion_cu03_lluvia.sql` | Análisis descriptivo de lluvia DGT y contexto AEMET; **solo lectura** |

**Dependencia importante:** la DGT debe cargarse *después* de las dimensiones temporales y municipales (INE): `02h` necesita identificar cada accidente con su municipio. AEMET puede cargarse en paralelo una vez creados el esquema y el calendario, pero aquí se muestra el orden **lineal verificado en el proyecto**.

Para **crear solo las tablas** que necesita Pentaho, basta con los pasos **0–4**. Para poblarlas con el procedimiento SQL de referencia, continuar con los demás pasos. `05b` puede ejecutarse también justo después del paso 4, independientemente de las cargas reales, y se revierte al terminar.

## 2. Archivos CSV y configuración de importación

Los CSV utilizados se encuentran en `data/processed/`. En **pgAdmin 4**, sobre la tabla correspondiente: clic derecho → **Import/Export Data** → **Import**, seleccionar el CSV, activar **Header: Yes**, **Encoding: UTF8**, **Quote: `"`** y utilizar el separador indicado.

| Origen | CSV de `data/processed/` | Tabla de staging | Delimitador | Filas esperadas |
|---|---|---|:---:|---:|
| INE | `INE_PROCESADO_ALICANTE_POBLACION_MUNICIPIOS_2023_2024.csv` | `staging.ine_poblacion_raw` | `;` | 282 |
| AEMET mensual | `AEMET_PROCESADO_ALICANTE_METEO_MENSUAL_ESTACIONES_2023_2024.csv` | `staging.aemet_mensual_raw` | `;` | 48 |
| AEMET normales | `AEMET_PROCESADO_ALICANTE_NORMALES_CLIMATICAS_1991_2020.csv` | `staging.aemet_normales_raw` | `;` | 24 |
| DGT unificado | `DGT_PROCESADO_ALICANTE_ACCIDENTES_UNIFICADOS_2023_2024.csv` | `staging.dgt_accidentes_raw` | `,` | 7.645 |

**No confundir** los delimitadores: **DGT usa coma**; **INE y AEMET usan punto y coma**. La tabla DGT contiene **73 columnas** en el mismo orden del CSV; las columnas `staging` son `TEXT` a propósito.

Las importaciones de pgAdmin **añaden** registros, no sobreescriben los existentes. Para repetir una importación completa de un CSV por error o desde cero:

1. Comprobar que la tabla elegida es exclusivamente el `staging` de esa fuente y que sus filas se pueden descartar.
2. Vaciar **solo esa tabla** (por ejemplo, `TRUNCATE TABLE staging.dgt_accidentes_raw;`).
3. Importar de nuevo el CSV correcto y verificar su recuento **antes** de lanzar el script de carga a `dw`.

No ejecutar `TRUNCATE` sobre las dimensiones o hechos del esquema `dw` para corregir un CSV mal importado. Las cargas de hechos emplean controles y `ON CONFLICT`; aun así, duplicar las filas del `staging` puede provocar errores de validación o resultados incorrectos.

## 3. Verificaciones mínimas después de cargar

Ejecutar en pgAdmin **conectado a `accidentes_alicante`**:

```sql
SELECT 'DGT: accidentes' AS tabla, COUNT(*) AS filas FROM dw.fact_accidente
UNION ALL SELECT 'INE: poblacion', COUNT(*) FROM dw.fact_poblacion_municipal
UNION ALL SELECT 'AEMET: mensual', COUNT(*) FROM dw.fact_clima_mensual
UNION ALL SELECT 'AEMET: normales', COUNT(*) FROM dw.fact_normal_climatologica
UNION ALL SELECT 'Municipios: incluyendo agrupado', COUNT(*) FROM dw.dim_municipio
UNION ALL SELECT 'Estaciones', COUNT(*) FROM dw.dim_estacion;
```

**Valores obtenidos en la carga de referencia:**

| Tabla | Filas |
|---|---:|
| `dw.fact_accidente` | 7.645 |
| `dw.fact_poblacion_municipal` | 282 |
| `dw.fact_clima_mensual` | 48 |
| `dw.fact_normal_climatologica` | 24 |
| `dw.dim_municipio` | 142 |
| `dw.dim_estacion` | 2 |

Para controlar el desglose de accidentes por año:

```sql
SELECT anio.anio, COUNT(*) AS accidentes
FROM dw.fact_accidente AS acc
JOIN dw.dim_anio AS anio ON anio.id_anio = acc.id_anio
GROUP BY anio.anio
ORDER BY anio.anio;
-- 2023 = 3887, 2024 = 3758.
```

Después ejecutar las consultas de `05_validacion.sql` y `05c_validacion_postcarga.sql` individualmente en pgAdmin si se desea visualizar los distintos resultados. La prueba `05b` debe ejecutarse **completa**: su transacción termina en `ROLLBACK` (las secuencias `IDENTITY` pueden avanzar, sin que se conserven filas sintéticas).

### Incidencias de calidad conocidas

- **DGT 2023, accidente ID `5118`:** `total_victimas_24h = 3`, frente a suma de categorías `2`. **No imputar** una víctima ficticia ni descartar el accidente.
- **Código municipal DGT `00000`:** 380 accidentes (171 en 2023 y 209 en 2024). Son de una agrupación sin municipio individual; **excluir** en tasas municipales con población.
- **AEMET:** dos registros mensuales sin temperatura media y algunos meses sin número de días lluviosos en la estación 8025. Preservar **`NULL`**, no reemplazar por cero.
- **Clima AEMET ≠ ambiente DGT:** los accidentes no incluyen el día completo del mes; no unir una medición diaria a un accidente concreto ni asignar automáticamente estación a municipio.

## 4. Integración con Pentaho (apartado de ETL)

El procedimiento SQL anterior permite **comprobar la estructura y reproducir los resultados**. La persona responsable de Pentaho debe usar las mismas tablas y reglas de negocio al diseñar sus transformaciones:

1. Crear las tablas mediante los scripts **01–04** (y los `staging` **02c**, **02e**, **02g** si las transformaciones los utilizan).
2. Importar/leer fuentes respetando codificación, separadores y tipos; validar recuentos y códigos.
3. Poblar dimensiones temporales y de referencia, municipio INE y estación AEMET **antes** de insertar hechos con claves foráneas.
4. Buscar las claves subrogadas de cada dimensión; no insertar manualmente valores en columnas `GENERATED ALWAYS`.
5. Mantener la clave DGT `(id_anio, id_accidente_dgt)` sin duplicados, registrar y conservar los `NULL` y ejecutar `05c` al finalizar.
6. Documentar la ejecución Pentaho (transformaciones, jobs, errores y resultados). **No duplicar simultáneamente** las cargas SQL `02d`, `02f`, `02h` y el flujo Pentaho contra las mismas tablas sin planificar una recarga controlada.

Las cargas SQL `02d`, `02f` y `02h` son **referencia funcional** y no sustituyen la justificación del trabajo ETL realizado en Pentaho.

## 5. Convenciones e idempotencia

- Tablas en `snake_case`; dimensión `dw.dim_<nombre>`, hecho `dw.fact_<nombre>`.
- Claves subrogadas `id_<dimension>`; `GENERATED ALWAYS AS IDENTITY` en el DDL.
- PK, FK, índices y restricciones se crean mediante **01–04**; `04` es reejecutable sin recrear FK o índices existentes.
- Las cargas SQL de `dw` utilizan `ON CONFLICT` para evitar duplicados, **siempre que el staging esté limpio**.
- `05`, `05c`, `06` y `06b` son de **solo lectura**. `05b` usa `ROLLBACK`.
- Los scripts de creación `CREATE TABLE IF NOT EXISTS` **no migran estructuras** si una tabla ya existe con columnas diferentes: una modificación del modelo requiere migración revisada.

## 6. Documentación del apartado 3

- [Diseño conceptual y bus matrix](../docs/diagramas/03_1_diseno_conceptual.md).
- [Modelo conceptual editable](../docs/diagramas/modelo_conceptual_alicante.drawio) y [PNG](../docs/diagramas/modelo_conceptual_alicante.png).
- [Diseño lógico](../docs/diagramas/03_2_diseno_logico.md), [Draw.io](../docs/diagramas/modelo_logico_alicante.drawio) y [PNG](../docs/diagramas/modelo_logico_alicante.png).
- [Diseño físico PostgreSQL](../docs/diagramas/03_3_diseno_fisico.md).

Estos ficheros deben integrarse mediante Pull Request a `develop` y finalmente revisarse antes de fusionar `develop` en `main`.
