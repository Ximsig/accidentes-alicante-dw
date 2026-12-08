# Apartado 4 — Procesos ETL y carga del Data Warehouse

Este directorio contiene los procesos de **extracción, limpieza, integración y carga** de los accidentes de tráfico con víctimas de la **provincia de Alicante** (`COD_PROVINCIA = 3`) en **2023 y 2024**. Se utilizan **Pentaho Data Integration (PDI) 10.2**, Python y PostgreSQL.

## 1. Resultado y alcance

El pipeline completo se ha ejecutado satisfactoriamente en **Windows 11** con Pentaho **10.2.0.0-222** y PostgreSQL. Procesa **7.645 accidentes**: **3.887 (2023)** y **3.758 (2024)**. El job principal es [`jobs/01_pipeline_completo.kjb`](jobs/01_pipeline_completo.kjb).

**Flujo real de carga:** el fichero DGT utilizado para cargar `staging.dgt_accidentes_raw` procede de la **cuarta transformación de Pentaho**, no de `data/processed/DGT_PROCESADO_ALICANTE_ACCIDENTES_UNIFICADOS_2023_2024.csv`. La etapa Python extrae las **73 columnas originales DGT** de la salida enriquecida de **103 columnas** y las ordena según la definición SQL de *staging*.

El enriquecimiento INE y AEMET permanece en el CSV final de 103 columnas; las tablas de población y clima del almacén se alimentan de los CSV específicos de `data/processed`. **No se afirma que las 30 columnas extra se almacenen directamente en `dw.fact_accidente`.**

## 2. Componentes y entradas/salidas

| Paso | Archivo | Función y entrada | Salida principal |
|---|---|---|---|
| 1 | `transformaciones/01_dgt_extraccion.ktr` | Lee los Excel DGT nacionales 2023/2024 y filtra Alicante | `data/interim/dgt_alicante_extraido.csv` (7.645 registros, 73 campos) |
| 2 | `transformaciones/02_dgt_limpieza.ktr` | Normaliza tipos, valida datos, revisa duplicados y perfila calidad | `data/interim/dgt_alicante_validados.csv` (7.645, 84 campos), `dgt_alicante_duplicados_clave.csv`, `dgt_alicante_perfil_calidad.csv` |
| 3 | `transformaciones/03_dgt_integracion_ine.ktr` | Une accidentes y población INE por municipio/año | `data/interim/dgt_ine_integrado.csv` (7.645, 89 campos) |
| 4 | `transformaciones/04_dgt_integracion_aemet.ktr` | Añade referencia meteorológica AEMET mensual | `data/interim/dgt_ine_aemet_integrado.csv` (7.645, 103 campos) |
| 5 | `scripts/05_cargar_dw.py` | Audita atípicos, adapta las 103 columnas a las 73 de *staging*, carga INE/AEMET/DGT y valida PostgreSQL | Tablas `staging` y `dw`; `data/interim/dgt_outliers_auditoria.csv` y `dgt_outliers_umbrales.csv` |

El job encadena las cuatro transformaciones y el cargador Python en ese orden. Las rutas de los `.ktr` y del script se resuelven desde el propio proyecto; no es necesario fijar la ruta del repositorio en el código Python.

## 3. Requisitos probados en Windows

- **Windows 11**, con **Pentaho Data Integration 10.2.0.0-222** y **Java 17**.
- **Python 3.10 o superior**, accesible mediante el comando `python` en la sesión que ejecuta Spoon.
- **PostgreSQL** con la base `accidentes_alicante`, accesible desde el equipo, y el modelo SQL del proyecto inicializado.
- Dependencias Python del repositorio (incluidas `psycopg2-binary` y `python-dotenv`).
- Entradas DGT nacionales en `data/raw/` y CSV procesados del equipo para **INE y AEMET** en `data/processed/`.

Desde la **raíz del repositorio**, instalar las dependencias:

```powershell
python -m pip install -r requirements.txt
```

La variante Windows del `.kjb` ejecuta **PowerShell incluido en Windows** para lanzar `python etl/scripts/05_cargar_dw.py`. **No requiere `psql.exe`, un archivo `pgpass.conf`, ni la carpeta `C:\ETL`** si se utiliza la conexión configurada con `.env`; estos requisitos pertenecían al antiguo script `05_cargar_dw.ps1`, sustituido por Python.

### Preparar PostgreSQL

Antes de la primera carga, crear la base `accidentes_alicante` y aplicar los archivos de estructura del apartado 3, en este orden:

1. `sql/01_crear_esquema.sql`
2. `sql/02_dimensiones.sql`
3. `sql/03_hechos.sql`
4. `sql/04_restricciones.sql`

**La carga de datos** (`02b`–`02h`) y la validación posterior (`05c`) las ejecuta automáticamente `05_cargar_dw.py`. Para una instalación desde cero, revisar también [`../sql/README.md`](../sql/README.md) y cualquier requisito específico del modelo SQL mantenido por el responsable del almacén.

Configurar un `.env` **local en la raíz del proyecto**, a partir de `.env.example`:

```dotenv
DB_HOST=localhost
DB_PORT=5432
DB_NAME=accidentes_alicante
DB_USER=postgres
DB_PASSWORD=TU_CONTRASENA_LOCAL
```

**Nunca subir `.env`, contraseñas, archivos `.pgpass` ni registros que las contengan.** El cargador admite también credenciales de libpq si no se proporciona contraseña mediante las variables de entorno.

## 4. Ejecución

### Opción A — Job completo en Windows (recomendada)

1. Abrir **Spoon**.
2. Abrir [`jobs/01_pipeline_completo.kjb`](jobs/01_pipeline_completo.kjb).
3. Comprobar que los archivos de entrada existen y que `python --version` funciona desde Windows.
4. Ejecutar el job con **Run**.
5. Revisar que todos los pasos terminen correctamente, especialmente `05_CARGAR_DW_POSTGRESQL` y la entrada final `FINALIZADO`.

El paso 05 debe registrar que carga `staging.dgt_accidentes_raw <= Pentaho 04` y finalizar con:

```text
OK: salida Pentaho auditada, cargada y comprobada en el Data Warehouse
```

Esta ejecución **escribe en PostgreSQL** y vuelve a cargar los datos de las tablas de *staging*. No ejecutarla contra una base ajena o compartida sin autorización.

### Opción B — Verificación sin escribir en PostgreSQL

Después de ejecutar las transformaciones 01–04, desde la raíz del proyecto:

```powershell
python etl/scripts/05_cargar_dw.py --solo-validar
```

El comando comprueba la estructura y el número de registros del CSV final de Pentaho, revisa las fuentes INE/AEMET y genera los dos informes de atípicos. **No se conecta a PostgreSQL ni modifica la base de datos.** Mensaje de éxito:

```text
OK: salida Pentaho verificada y atípicos auditados; base de datos no modificada
```

### Opción C — Solo el paso de carga

Una vez producida la salida de la transformación 04:

```powershell
python etl/scripts/05_cargar_dw.py
```

El cargador emplea `psycopg2` para conectarse e importar los CSV; aplica la carga SQL existente, verifica recuentos y comprueba la ausencia de duplicados. Si **no existe** `data/interim/dgt_ine_aemet_integrado.csv`, se detiene: **no sustituye la salida de Pentaho por el CSV DGT procesado compartido**.

## 5. Validaciones y calidad

- Provincia `03`; años 2023 y 2024; mes, día de semana y hora dentro del dominio esperado.
- **7.645 claves `(ANYO, ID_ACCIDENTE)` diferentes**, sin duplicados detectados.
- Código DGT de municipio conservado como texto de **cinco caracteres**, incluidos los ceros iniciales y `00000` (municipios agrupados).
- Perfil de calidad de la transformación 02: **409 combinaciones** de valores/estados para los campos analizados; no equivale a 409 errores.
- Recuentos de la carga: 7.645 accidentes, 282 registros de población municipal, 48 registros meteorológicos mensuales, 24 normales climatológicas, 142 entradas de municipio y 2 estaciones.
- Verificación de recuentos anuales, duplicados y medidas mediante las consultas de validación SQL.

### Auditoría de valores atípicos

El cargador calcula umbrales exploratorios de **percentil 99 (P99)** para `TOTAL_VICTIMAS_24H`, `TOTAL_VICTIMAS_30DF`, `TOTAL_VEHICULOS`, `TOTAL_MU24H`, `TOTAL_HG24H` y `KM`. También busca valores negativos, medidas obligatorias vacías e inconsistencias entre totales y categorías de víctimas.

En la ejecución verificada se generaron **273 incidencias descriptivas**. Estas se guardan en:

- `data/interim/dgt_outliers_auditoria.csv`: año, accidente, variable, valor, regla y acción.
- `data/interim/dgt_outliers_umbrales.csv`: variables y umbrales P99 aplicados.

**Tratamiento aplicado:** los valores que superan P99 se **conservan y etiquetan para revisión** (`CONSERVADO_PARA_REVISION`); no se borran ni imputan automáticamente, pues los siniestros graves son relevantes para el análisis. Las incidencias de dominio/obligatoriedad se señalan y bloquean la carga; las discordancias internas se conservan para revisión. Como ejemplo, el accidente DGT **5118 (2023)** declara tres víctimas a 24 h, mientras que la suma de las categorías es dos.

P99 no es un límite normativo y una observación atípica **no implica por sí sola que el registro sea incorrecto**.

## 6. Limitaciones y reproducibilidad

- **Probado:** ejecución del job completo en **Windows 11**; procesamiento y auditoría con el cargador Python en Ubuntu/WSL sin conexión a la base de datos.
- **No validado por completo:** ejecución del **job Linux** con Kitchen y carga real a PostgreSQL. La portabilidad Linux es una mejora opcional, no un requisito cumplido del job entregado.
- El paso Shell del job principal es específico de Windows porque invoca PowerShell; el **script Python** no depende de `psql.exe`, ni de `C:\ETL`.
- Los totales esperados y ciertos controles son **específicos del conjunto Alicante 2023–2024**; si se cambian fuentes o años, deben actualizarse las reglas y revalidarse el pipeline.
- **AEMET:** se incorpora una referencia **mensual** de estación, no el tiempo real de cada accidente en su ubicación y hora. No debe interpretarse como relación causal directa.
- **IGN:** el recorte de cartografía de Alicante no forma parte de este ETL; corresponde al trabajo de fuentes/geografía del proyecto.

## 7. Evidencias y seguridad

En [`evidencias/`](evidencias/) se guardan las capturas del flujo y las validaciones, incluida `pipeline_completo_postgresql_python.png` (job finalizado correctamente en Windows), junto con copias pequeñas de los informes `dgt_outliers_auditoria.csv` y `dgt_outliers_umbrales.csv`.

Los archivos de `data/interim/` son **resultados reproducibles**, no es necesario incluirlos completos en Git. No subir entornos virtuales (`.venv/`, `.venv-linux/`), credenciales ni datos de conexión personales.

---

**Responsabilidad:** apartado 4 (ETL, integración y carga). El esquema del Data Warehouse y los casos de uso SQL se documentan en `sql/` y `docs/diagramas/` por el apartado 3.
