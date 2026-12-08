# Datos

| Carpeta | Contenido | ¿Se modifica a mano? |
|---|---|---|
| `raw/` | Archivos tal cual se descargan de la fuente | **Nunca** |
| `interim/` | Resultados intermedios del ETL | No, los genera Pentaho |
| `processed/` | CSV de Alicante filtrados y normalizados que usan el ETL y la carga | No |
| `external/` | Datos de apoyo (municipios de Wikidata) | No, los genera un script |
| `geo/` | Límites municipales del IGN recortados a Alicante (`municipios_alicante.gpkg`, en Git LFS) | No |

## Archivos originales (`raw/`)

El inventario completo, con tamaño y SHA256 de cada archivo, está en [`docs/memoria/LEEME_INVENTARIO_Y_ESTADO_ARCHIVOS.txt`](../docs/memoria/LEEME_INVENTARIO_Y_ESTADO_ARCHIVOS.txt).

| Archivo | Fuente | URL de descarga | Fecha de descarga | Notas |
|---|---|---|---|---|
| `DGT_ORIGINAL_ESPANA_ACCIDENTES_CON_VICTIMAS_2023.xlsx` | DGT | [Microdatos 2023](https://www.dgt.es/menusecundario/dgt-en-cifras/dgt-en-cifras-resultados/dgt-en-cifras-detalle/Ficheros-microdatos-de-accidentes-con-victimas-2023/) | 2026-11-13 | Toda España; el ETL filtra Alicante |
| `DGT_ORIGINAL_ESPANA_ACCIDENTES_CON_VICTIMAS_2024.xlsx` | DGT | [Microdatos 2024](https://www.dgt.es/menusecundario/dgt-en-cifras/dgt-en-cifras-resultados/dgt-en-cifras-detalle/Ficheros-de-microdatos-de-accidentes-con-victimas-2024/) | 2026-11-13 | Toda España; el ETL filtra Alicante |
| `docs/fuentes/DGT_REFERENCIA_DICCIONARIO_VARIABLES_ACCIDENTES.xlsx` | DGT | Misma página | 2026-11-13 | Significado de cada código |
| `INE_ORIGINAL_ALICANTE_POBLACION_MUNICIPIOS_TABLA_2856.xlsx` | INE | [Tabla 2856](https://www.ine.es/jaxiT3/Tabla.htm?t=2856) | 2026-11-13 | Población municipal |
| `INE_ORIGINAL_ALICANTE_CAPITAL_TASA_MORTALIDAD_TRAFICO_TABLA_61798.xlsx` | INE | [Tabla 61798](https://www.ine.es/jaxiT3/Tabla.htm?t=61798) | 2026-11-13 | Solo Alicante capital |
| `AEMET_ORIGINAL_ESTADISTICAS_METEOROLOGICAS_2023.zip` | AEMET | [Estadísticas meteorológicas](https://www.aemet.es/es/datos_abiertos/estadisticas/estadistica_meteorofenologicas) | 2026-11-13 | Mensuales y normales en ZIP internos |
| `AEMET_ORIGINAL_ESTADISTICAS_METEOROLOGICAS_2024.zip` | AEMET | Misma página | 2026-11-13 | Ídem |
| `geo/municipios_alicante.gpkg` | IGN / CNIG | [Límites municipales](https://centrodedescargas.cnig.es/CentroDescargas/limites-municipales-provinciales-autonomicos) | 2026-11-13 | Recortado a la provincia de Alicante (CODNUT3 = ES521) |

## Datos externos (`external/`)

| Archivo | Cómo se genera |
|---|---|
| `wikidata_municipios_alicante.csv` | `python rdf/scripts/descargar_wikidata.py` |

## Reglas

- Si un archivo pesa más de 50 MB, **no se sube**: se añade al `.gitignore` y se documenta aquí cómo descargarlo.
- No se renombran los archivos originales; así se puede comprobar que son los de la fuente.
