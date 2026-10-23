# Datos

| Carpeta | Contenido | ¿Se modifica a mano? |
|---|---|---|
| `raw/` | Archivos tal cual se descargan de la fuente | **Nunca** |
| `interim/` | Resultados intermedios del ETL | No, los genera Pentaho |
| `processed/` | Datos finales limpios e integrados | No, los genera Pentaho |
| `external/` | Datos de apoyo (Wikidata, tablas de equivalencias) | No, los genera un script |

## Archivos originales (`raw/`)

> Rellenad esta tabla cada vez que descarguéis un archivo.

| Archivo | Fuente | URL de descarga | Fecha de descarga | Notas |
|---|---|---|---|---|
| `TABLA_ACCIDENTES_23.XLSX` | DGT | [Microdatos 2023](https://www.dgt.es/menusecundario/dgt-en-cifras/dgt-en-cifras-resultados/dgt-en-cifras-detalle/Ficheros-microdatos-de-accidentes-con-victimas-2023/) | | Toda España; se filtra Alicante en el ETL |
| `TABLA_ACCIDENTES_24.XLSX` | DGT | [Microdatos 2024](https://www.dgt.es/menusecundario/dgt-en-cifras/dgt-en-cifras-resultados/dgt-en-cifras-detalle/Ficheros-de-microdatos-de-accidentes-con-victimas-2024/) | | Toda España; se filtra Alicante en el ETL |
| `Diccionario_Tabla_Accidentes.xlsx` | DGT | Misma página | | Significado de cada código |
| | AEMET | | | |
| | INE | | | |
| | IGN | | | |

## Datos externos (`external/`)

| Archivo | Cómo se genera |
|---|---|
| `wikidata_municipios_alicante.csv` | `python rdf/scripts/descargar_wikidata.py` |

## Reglas

- Si un archivo pesa más de 50 MB, **no se sube**: se añade al `.gitignore` y se documenta aquí cómo descargarlo.
- No se renombran los archivos originales; así se puede comprobar que son los de la fuente.
