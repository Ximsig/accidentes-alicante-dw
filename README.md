# Accidentes de tráfico con víctimas en la provincia de Alicante (2023–2024)

Almacén de datos que integra los microdatos de accidentes con víctimas de la **DGT** con información meteorológica de **AEMET** y datos territoriales del **INE** y el **IGN**, para analizar dónde, cuándo y en qué condiciones se producen los accidentes en la provincia de Alicante y con qué gravedad.

Proyecto de la asignatura **Adquisición y Preparación de Datos (APD)**, curso 2026-27, Universidad de Alicante.

---

## Preguntas que responde el sistema

| Caso de uso | Pregunta |
|---|---|
| CU01 | ¿En qué municipios y carreteras de Alicante se registran más accidentes? |
| CU02 | ¿En qué horas, días de la semana y meses ocurren más accidentes? |
| CU03 | ¿Existen diferencias en la gravedad según las condiciones meteorológicas? |
| CU04 | ¿Cómo varía la accidentalidad entre vías urbanas e interurbanas y según la iluminación? |
| CU05 | ¿Cómo ha cambiado el número de accidentes y su gravedad entre 2023 y 2024? |

**Métricas principales:** nº de accidentes, fallecidos, heridos (hospitalizados y no hospitalizados), % de accidentes mortales y variación interanual.

---

## Arquitectura

```mermaid
flowchart LR
    DGT[DGT<br/>microdatos accidentes] --> ETL
    AEMET[AEMET<br/>OpenData] --> ETL
    INE[INE<br/>códigos municipales] --> ETL
    IGN[IGN<br/>datos geográficos] --> ETL
    ETL[Pentaho Data Integration<br/>extracción · limpieza · integración] --> DW[(PostgreSQL<br/>modelo en estrella)]
    DW --> VIZ[Visualizaciones]
    DW --> RDF[Tripletas RDF<br/>schema.org]
    WD[Wikidata] -.enriquecimiento.-> RDF
```

---

## Estructura del repositorio

```
├── data/
│   ├── raw/          # Datos originales descargados, sin tocar
│   ├── interim/      # Datos intermedios generados por el ETL
│   ├── processed/    # Datos finales listos para cargar
│   └── external/     # Datos de apoyo (p. ej. municipios de Wikidata)
├── docs/
│   ├── fuentes/      # Fichas de cada fuente de datos (apartado 2)
│   ├── diagramas/    # Modelos conceptual, lógico y físico (apartado 3)
│   └── memoria/      # Memoria final del proyecto (apartado 7)
├── sql/              # Scripts de creación, carga y validación del almacén (apartado 3)
├── etl/
│   ├── transformaciones/   # Transformaciones de Pentaho (.ktr)
│   └── jobs/               # Trabajos de Pentaho (.kjb)
├── rdf/
│   ├── consultas/    # Consultas SPARQL (Wikidata, validación)
│   ├── mapeos/       # Definición del mapeo tabla → schema.org
│   ├── scripts/      # Scripts de generación y validación de tripletas
│   ├── shapes/       # Formas SHACL para validar
│   └── salida/       # Tripletas generadas (.ttl)
└── viz/              # Visualizaciones (apartado 6)
```

Cada carpeta tiene su propio `README.md` con lo que debe contener.

---

## Requisitos

| Herramienta | Versión | Uso |
|---|---|---|
| PostgreSQL | <!-- TODO: versión --> 16 o superior | Almacén de datos |
| Pentaho Data Integration (Spoon) | <!-- TODO: versión usada en clase --> | Procesos ETL |
| Java | La que exija la versión de PDI | Ejecutar Pentaho |
| Python | 3.10 o superior | Generación y validación RDF, descarga de Wikidata |
| Git | — | Control de versiones |

Dependencias de Python:

```bash
pip install -r requirements.txt
```

---

## Cómo reproducir el proyecto

> Los pasos se completarán a medida que avance cada apartado.

1. **Clonar el repositorio**
   ```bash
   git clone https://github.com/<usuario>/accidentes-alicante-dw.git
   cd accidentes-alicante-dw
   ```
2. **Descargar los datos originales** en `data/raw/` siguiendo las instrucciones de [`data/README.md`](data/README.md).
3. **Configurar la conexión a la base de datos**: copiar `.env.example` a `.env` y rellenar los datos.
4. **Crear el almacén**: ejecutar en orden los scripts de [`sql/`](sql/README.md).
5. **Ejecutar el ETL**: abrir en Spoon el job principal de [`etl/jobs/`](etl/README.md) y lanzarlo.
6. **Validar la carga**: ejecutar las consultas de validación de `sql/`.
7. **Generar las tripletas RDF**: ver [`rdf/README.md`](rdf/README.md).
8. **Visualizaciones**: ver [`viz/README.md`](viz/README.md).

---

## Fuentes de datos

| Fuente | Datos | Periodo | Atribución exigida |
|---|---|---|---|
| [DGT – Microdatos de accidentes con víctimas](https://www.dgt.es/menusecundario/dgt-en-cifras/dgt-en-cifras-resultados/dgt-en-cifras-detalle/Ficheros-de-microdatos-de-accidentes-con-victimas-2024/) | Accidentes con víctimas (tabla + diccionario) | 2023, 2024 | Fuente: DGT |
| [AEMET OpenData](https://opendata.aemet.es/) | Observaciones meteorológicas | 2023, 2024 | © AEMET / Fuente: AEMET |
| [INE](https://www.ine.es/) | Relación de municipios y códigos | — | Fuente: INE |
| [IGN / CNIG](https://centrodedescargas.cnig.es/) | Datos geográficos | — | CC BY 4.0 ign.es |
| [Wikidata](https://www.wikidata.org/) | Enriquecimiento de municipios | — | CC0 (sin requisito) |

Las condiciones detalladas de cada fuente están en [`LICENSE-DATA.md`](LICENSE-DATA.md) y en [`docs/fuentes/`](docs/fuentes/README.md).

---

## Equipo

| Integrante | Rol | Apartados |
|---|---|---|
| Miguel | Análisis, fuentes y visualizaciones | 1, 2, 6 |
| Lucas | Modelado y almacén de datos | 3 |
| Blanca | Procesos ETL con Pentaho | 4 |
| Ximo | Datos semánticos y documentación técnica | 5, 7, 8 |

---

## Licencia

- **Código** (SQL, transformaciones de Pentaho, scripts): [MIT](LICENSE).
- **Documentación y datos derivados**: [CC BY 4.0](LICENSE-DATA.md).
- **Datos originales**: sujetos a las condiciones de reutilización de cada organismo (ver [`LICENSE-DATA.md`](LICENSE-DATA.md)).
