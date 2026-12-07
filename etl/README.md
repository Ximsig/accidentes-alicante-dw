# Apartado 4 — ETL DGT, INE, AEMET y carga al Data Warehouse

## Objetivo y fuentes

Ámbito: provincia de Alicante (`COD_PROVINCIA=3`), accidentes DGT 2023–2024. Las cuatro transformaciones Pentaho generan un conjunto DGT de **7.645 accidentes** (3.887 en 2023; 3.758 en 2024), un perfil de calidad y un fichero enriquecido con INE y climatología AEMET mensual. Los archivos `data/processed` del equipo sirven para las dimensiones de INE y AEMET; **el DGT cargado al DW procede de la salida de Pentaho, no del CSV DGT procesado por Miguel**.

## Flujo y ficheros

| Orden | Paso | Entrada | Salida |
|---|---|---|---|
| 1 | `transformaciones/01_dgt_extraccion.ktr` | Excel DGT nacional 2023 y 2024 (`data/raw`) | `data/interim/dgt_alicante_extraido.csv` (7.645 × 73) |
| 2 | `transformaciones/02_dgt_limpieza.ktr` | CSV extraído | `data/interim/dgt_alicante_validados.csv` (7.645 × 84), `dgt_alicante_duplicados_clave.csv`, `dgt_alicante_perfil_calidad.csv` |
| 3 | `transformaciones/03_dgt_integracion_ine.ktr` | DGT limpio + población INE `data/processed` | `data/interim/dgt_ine_integrado.csv` (7.645 × 89) |
| 4 | `transformaciones/04_dgt_integracion_aemet.ktr` | DGT–INE + AEMET mensual `data/processed` | `data/interim/dgt_ine_aemet_integrado.csv` (**7.645 × 103**) |
| 5 | `scripts/05_cargar_dw.py` | **CSV de 103 campos producido en paso 4** + INE/AEMET `data/processed` | Audita outliers; convierte únicamente las **73 variables DGT** al orden requerido por `staging.dgt_accidentes_raw`, carga PostgreSQL y valida hechos |

**Decisión de diseño:** `staging.dgt_accidentes_raw` tiene 73 columnas originales y no puede recibir directamente las 103 columnas enriquecidas; el adaptador Python utiliza los nombres y el orden del DDL SQL, no posiciones arbitrarias. Los campos añadidos durante la integración siguen disponibles en el CSV de 103 columnas para análisis y trazabilidad, mientras que las tablas de clima y población del DW se cargan desde sus fuentes específicas. No se afirma que las 30 columnas extra se materialicen en `dw.fact_accidente`.

Los códigos `COD_MUNICIPIO` son texto de cinco dígitos, se conservan ceros iniciales (incluido `00000` para municipios agrupados), y se comprueba la clave `(ANYO, ID_ACCIDENTE)` antes de escribir en PostgreSQL.

## Requisitos para ejecutar

1. Pentaho Data Integration 10.2 (Spoon) con Java, para los cuatro `.ktr`.
2. **Python 3.10+** (instalado y visible en PATH), PostgreSQL y dependencias desde la raíz:
   ```bash
   python -m pip install -r requirements.txt
   ```
3. Base local `accidentes_alicante` creada y estructura inicial SQL (scripts `01_crear_esquema.sql`, `02_dimensiones.sql`, `03_hechos.sql`, `04_restricciones.sql`) aplicada previamente **en ese orden**, según la documentación del apartado 3.
4. Archivo `.env` local, siguiendo `.env.example`, con `DB_HOST`, `DB_PORT`, `DB_USER`, `DB_NAME` y `DB_PASSWORD`. **No subir `.env` ni contraseñas**. En ausencia de `DB_PASSWORD`, libpq puede usar `pgpass.conf` / `.pgpass` configurados fuera del repositorio.
5. Los CSV de INE y AEMET deben estar presentes en `data/processed/` con nombres y encabezados originales.

### Prueba sin tocar la base de datos

Desde la carpeta raíz del proyecto, después de ejecutar Pentaho 01–04:

```bash
python etl/scripts/05_cargar_dw.py --solo-validar
```

Comprueba que hay 103 columnas únicas, que están las 73 variables DGT, los 7.645 registros, provincia 03, fechas, ausencia de duplicados y códigos de municipio de cinco dígitos. **Si falta la salida de la cuarta transformación, falla; no vuelve a utilizar silenciosamente el CSV DGT de Miguel**.

### Carga completa (Windows, Linux o macOS)

```bash
python etl/scripts/05_cargar_dw.py
```

Este comando utiliza `psycopg2` y **no requiere** `psql.exe`, `PowerShell` ni `C:\ETL`. Carga INE, AEMET y el DGT generado por Pentaho, ejecuta los SQL `02b`, `02c`, `02e`, `02g`, `02d`, `02f`, `02h`, `05c` y valida las tablas. La importación de los cuatro *staging* se realiza en **una transacción**; en caso de error hace rollback. Las dimensiones/hechos se cargan con los SQL reejecutables existentes.

En **Windows** se incluye `jobs/01_pipeline_completo.kjb`, que encadena 01→02→03→04→05 y utiliza `powershell.exe` **solo como lanzador de Python** en Spoon. Para **Linux/macOS**, el script Python funciona sin cambios y se puede ejecutar inmediatamente después de las cuatro transformaciones desde terminal; se incluye `jobs/01_pipeline_completo_linux.kjb` como variante para entornos Unix (requiere verificar configuración del paso Shell en el equipo). No se asegura que un mismo fichero `.kjb` sea ejecutable sin cambios en todos los sistemas.

El anterior `scripts/05_cargar_dw.ps1` queda únicamente como archivo **legado**, para reproducir resultados anteriores; **no usarlo para la entrega final** porque lee el DGT procesado compartido y no la salida de Pentaho.

## Tratamiento de datos atípicos (*outliers*)

La etapa 05 audita `TOTAL_VICTIMAS_24H`, `TOTAL_VICTIMAS_30DF`, `TOTAL_VEHICULOS`, `TOTAL_MU24H`, `TOTAL_HG24H` y `KM` usando el **percentil 99 (P99)**, además de detectar valores negativos, víctimas menores que uno, medidas obligatorias vacías e inconsistencias entre el total de víctimas a 24 horas y sus categorías.

Genera:

- `data/interim/dgt_outliers_auditoria.csv`: año, ID, variable, valor, regla y acción.
- `data/interim/dgt_outliers_umbrales.csv`: umbral P99 por variable.

**Política:** los valores superiores al P99 se etiquetan como `CONSERVADO_PARA_REVISION`, **no se eliminan ni sustituyen**, dado que los accidentes graves son justamente parte del fenómeno a estudiar. Los valores negativos y medidas inválidas bloquean la carga; las discordancias internas se conservan documentadas para contrastar con el origen. Un caso ya detectado: accidente 5118 de 2023 (`TOTAL_VICTIMAS_24H=3` frente a suma de categorías 2). Los umbrales P99 son exploratorios; **no deben interpretarse como límites legales o de plausibilidad física**.

## Validación de resultados y límites

Al finalizar el DW se esperan: `fact_accidente=7645`, `fact_poblacion_municipal=282`, `fact_clima_mensual=48`, `fact_normal_climatologica=24`, `dim_municipio=142`, `dim_estacion=2`; además de recuentos anuales y cero claves duplicadas. Los scripts SQL originales aportan controles adicionales.

**AEMET:** la estación 8025 y la climatología mensual son una **referencia temporal**, no una medición meteorológica exacta en cada lugar y hora del siniestro. **IGN:** el apartado 4 no implementa por sí solo un recorte geográfico de IGN; corresponde a fuentes/geografía (apartado 2).

Para evidencias, guardar captura del job con `result=[true]`, salida de la carga Python y recuentos PostgreSQL en `etl/evidencias/`, sin datos de acceso ni secretos. Con la modificación es **obligatoria una nueva ejecución completa en el equipo**, porque el resultado anterior probado correspondía al cargador PowerShell legado.
