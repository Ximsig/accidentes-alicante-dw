# Procesos ETL (Pentaho Data Integration)

| Carpeta | Contenido |
|---|---|
| `transformaciones/` | Transformaciones (`.ktr`) |
| `jobs/` | Trabajos (`.kjb`) que encadenan las transformaciones |

## Orden de ejecución

> Completar cuando estén hechas.

| Paso | Archivo | Qué hace |
|---|---|---|
| 1 | | Extracción y filtrado de accidentes de Alicante |
| 2 | | Limpieza: nulos, duplicados, outliers |
| 3 | | Integración con AEMET, INE e IGN |
| 4 | | Carga de dimensiones |
| 5 | | Carga de la tabla de hechos |

El job principal (`jobs/main.kjb`) lanza todo en orden.

## Para que sea reproducible

- **Rutas relativas** con `${Internal.Entry.Current.Directory}`. Ejemplo:
  `${Internal.Entry.Current.Directory}/../../data/raw/TABLA_ACCIDENTES_24.XLSX`
- **Conexión a la BD** con variables (`${DB_HOST}`, `${DB_NAME}`…), no con datos escritos a mano.
- No subir `kettle.properties` ni nada de la carpeta `.kettle/`.
