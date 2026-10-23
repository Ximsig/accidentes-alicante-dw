# Datos semánticos (RDF con schema.org)

| Carpeta | Contenido |
|---|---|
| `consultas/` | Consultas SPARQL (Wikidata y validación de las tripletas) |
| `mapeos/` | Correspondencia entre columnas del almacén y propiedades de schema.org |
| `scripts/` | Scripts de descarga, generación y validación |
| `shapes/` | Formas SHACL para validar las tripletas |
| `salida/` | Tripletas generadas en Turtle (`.ttl`) |

## Enriquecimiento con Wikidata

Los municipios se enlazan con Wikidata por su **código INE** (propiedad [P772](https://www.wikidata.org/wiki/Property:P772)). La consulta devuelve los 141 municipios de la provincia con su QID, población, superficie y coordenadas.

```bash
python rdf/scripts/descargar_wikidata.py
```

Genera `data/external/wikidata_municipios_alicante.csv`. El script avisa si no salen exactamente 141 municipios.

> La consulta no filtra por "municipio de España" (P31) a propósito: Elche y Biar tienen otra clasificación en Wikidata y se quedarían fuera.

## Modelo (borrador)

| Concepto | schema.org |
|---|---|
| Accidente | `schema:Event` |
| Fecha y hora | `schema:startDate` |
| Lugar del accidente | `schema:location` → `schema:Place` |
| Municipio | `schema:City` + `schema:sameAs` (Wikidata) |
| Provincia | `schema:AdministrativeArea` vía `schema:containedInPlace` |
| Coordenadas | `schema:geo` → `schema:GeoCoordinates` |
| Víctimas, meteorología, iluminación, tipo de vía | `schema:additionalProperty` → `schema:PropertyValue` |

## Pasos

1. `python rdf/scripts/descargar_wikidata.py` → municipios de Wikidata.
2. Generar las tripletas a partir del almacén → `rdf/salida/accidentes.ttl`.
3. Validar con SHACL (`rdf/shapes/`).
