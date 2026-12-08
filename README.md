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
│   ├── raw/          # Datos originales descargados, sin tocar (DGT, INE, AEMET)
│   ├── interim/      # Salidas intermedias de Pentaho (no se suben, se regeneran)
│   ├── processed/    # CSV de Alicante filtrados y normalizados
│   ├── external/     # Apoyo: municipios de Wikidata
│   └── geo/          # Límites municipales del IGN recortados a Alicante (Git LFS)
├── docs/
│   ├── fuentes/      # Fichas y reglas de calidad de cada fuente (apartado 2)
│   ├── diagramas/    # Diseño conceptual, lógico y físico (apartado 3)
│   └── memoria/      # Memoria final del proyecto (apartado 7)
├── sql/              # Creación, carga, validación y consultas del almacén (apartado 3)
├── etl/
│   ├── transformaciones/   # Transformaciones de Pentaho 01–04 (.ktr)
│   ├── jobs/               # Job principal 01_pipeline_completo.kjb
│   ├── scripts/            # 05_cargar_dw.py: carga la salida de Pentaho en PostgreSQL
│   └── evidencias/         # Capturas y auditoría de atípicos (apartado 4)
├── rdf/
│   ├── consultas/    # Consultas SPARQL de los casos de uso y de Wikidata
│   ├── mapeos/       # Mapeo a schema.org, vocabularios DGT y ejemplo
│   ├── scripts/      # Generación, consulta y validación de tripletas
│   ├── shapes/       # Formas SHACL
│   └── salida/       # Tripletas generadas, resultados e informe de validación (apartado 5)
└── viz/              # Visualizaciones (apartado 6)
```

Cada carpeta tiene su propio `README.md` con el detalle.

---

## Requisitos

| Herramienta | Versión | Uso |
|---|---|---|
| PostgreSQL | 18 (probado con pgAdmin 4) | Almacén de datos |
| Pentaho Data Integration (Spoon) | 10.2.0.0-222 | Procesos ETL |
| Java | 17 | Ejecutar Pentaho |
| Python | 3.10 o superior | Carga del almacén, RDF (generación, consultas y SHACL), visualizaciones |
| Git + Git LFS | — | Control de versiones (LFS para el GeoPackage del IGN) |

Dependencias de Python:

```bash
pip install -r requirements.txt
```

---

## Cómo reproducir el proyecto

El job de Pentaho se ha probado en **Windows 11**. Los pasos de Python funcionan en cualquier sistema.

1. **Clonar el repositorio e instalar dependencias**
   ```bash
   git lfs install
   git clone https://github.com/Ximsig/accidentes-alicante-dw.git
   cd accidentes-alicante-dw
   pip install -r requirements.txt
   ```
2. **Datos.** Los originales y los procesados ya están en `data/`; su origen y fecha de descarga (2026-11-13) están en [`data/README.md`](data/README.md).
3. **Conexión a la base de datos.** Copiar `.env.example` a `.env` y rellenar la contraseña. El `.env` no se sube.
4. **Crear el almacén.** Crear la base `accidentes_alicante` y ejecutar `sql/01_crear_esquema.sql`, `02_dimensiones.sql`, `03_hechos.sql` y `04_restricciones.sql` (detalle en [`sql/README.md`](sql/README.md)).
5. **ETL y carga.** Abrir en Spoon [`etl/jobs/01_pipeline_completo.kjb`](etl/README.md) y ejecutarlo. Lanza las cuatro transformaciones y `etl/scripts/05_cargar_dw.py`, que carga la salida de Pentaho en PostgreSQL y comprueba los recuentos. Debe terminar con `OK: salida Pentaho auditada, cargada y comprobada en el Data Warehouse`.
6. **Validar y consultar el almacén.** `sql/05c_validacion_postcarga.sql` y `sql/06_consultas_casos_uso.sql`.
7. **Tripletas RDF** ([`rdf/README.md`](rdf/README.md)):
   ```bash
   python rdf/scripts/generar_rdf.py --ejemplo   # grafo completo + extracto de ejemplo
   python rdf/scripts/consultar.py               # consultas SPARQL de los casos de uso
   python rdf/scripts/validar_shacl.py           # validación SHACL (unos minutos)
   ```
8. **Visualizaciones** ([`viz/README.md`](viz/README.md)):
   ```bash
   python viz/visual1.py   # evolución mensual (CU02)
   python viz/visual2.py   # mapa por municipio (CU01)
   ```

---

## Fuentes de datos

| Fuente | Datos | Periodo | Atribución exigida |
|---|---|---|---|
| [DGT – Microdatos de accidentes con víctimas](https://www.dgt.es/menusecundario/dgt-en-cifras/dgt-en-cifras-resultados/dgt-en-cifras-detalle/Ficheros-de-microdatos-de-accidentes-con-victimas-2024/) | Accidentes con víctimas (tabla + diccionario) | 2023, 2024 | Fuente: DGT |
| [AEMET](https://www.aemet.es/es/datos_abiertos/estadisticas/estadistica_meteorofenologicas) | Estadísticas mensuales por estación y normales 1991–2020 | 2023, 2024 | © AEMET / Fuente: AEMET |
| [INE](https://www.ine.es/jaxiT3/Tabla.htm?t=2856) | Población por municipio (tabla 2856) | 2023, 2024 | Fuente: INE |
| [IGN / CNIG](https://centrodedescargas.cnig.es/) | Límites municipales recortados a Alicante (mapa de la visualización 2) | 2023, 2024 | CC BY 4.0 ign.es |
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