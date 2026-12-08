# Instituto Geográfico Nacional (IGN) / Centro Nacional de Información Geográfica (CNIG)

| Campo | Valor |
|---|---|
| Organismo | Instituto Geográfico Nacional (IGN) y Centro Nacional de Información Geográfica (CNIG) |
| URL | https://centrodedescargas.cnig.es/CentroDescargas/limites-municipales-provinciales-autonomicos |
| Formato | Shapefile original y GeoPackage (.gpkg) como formato de salida previsto para los datos recortados |
| Periodo cubierto | Cartografía de límites administrativos correspondiente a 2023 y 2024 |
| Granularidad | Límites administrativos municipales, con una geometría por municipio |
| Frecuencia de actualización | Según las actualizaciones de la cartografía oficial del IGN |
| Licencia / condiciones | CC BY 4.0, con reconocimiento de la autoría y procedencia de la información geográfica |
| Fecha de descarga | Nov 13, 2026 |

**Qué aporta al proyecto:**

Proporciona la información geográfica de los límites administrativos municipales necesaria para representar espacialmente los accidentes de tráfico de la provincia de Alicante. Permite asociar los resultados estadísticos de cada municipio con su correspondiente geometría y elaborar mapas temáticos de siniestralidad vial.

**Campos que usamos:**

| Campo original | Descripción | Se usa para |
|---|---|---|
| CODNUT3 | Código NUTS 3 de la provincia | Filtrar los municipios de Alicante mediante el valor `ES521` |
| Código municipal | Identificador del municipio (comprobar nombre original) | Relacionar las geometrías con los datos de DGT e INE |
| Nombre municipal | Denominación del municipio (comprobar nombre original) | Identificación de los municipios en el mapa |
| geometry | Geometría espacial del municipio | Representación de los límites municipales |

**Limitaciones y problemas de calidad detectados:**

- Los archivos GeoPackage descargados inicialmente no se utilizaron porque eran punteros de Git LFS y no contenían los datos geográficos; se utilizó el shapefile original del IGN, recortándolo a la provincia de Alicante para trabajar únicamente con los municipios del proyecto.
- El recorte se realiza mediante el campo `CODNUT3`, utilizando el valor `ES521`.
- El formato GeoPackage permite almacenar la información geográfica resultante en un único archivo, facilitando su utilización en el proyecto.
- La información del IGN representa límites administrativos y no contiene información sobre accidentes de tráfico.
- Es necesario validar los códigos municipales para asegurar la correspondencia con los utilizados por DGT e INE.

**Cómo se enlaza con las demás fuentes:**

- Con DGT: mediante el código municipal, asociando los accidentes agregados por municipio con sus correspondientes geometrías para elaborar mapas de siniestralidad.
- Con INE: mediante el código municipal, relacionando la población de cada municipio con sus límites geográficos.
- Con AEMET: mediante la ubicación geográfica de las estaciones meteorológicas, para contextualizar espacialmente las estadísticas climáticas.

**Decisión sobre los datos geográficos:**

Se utilizará la cartografía oficial del IGN como fuente de los límites administrativos municipales. Los datos nacionales se recortarán a la provincia de Alicante mediante el código `CODNUT3 = ES521` y se convertirán a formato GeoPackage para reducir el volumen de información y facilitar su uso en las visualizaciones.

Los GeoPackage nacionales de `data/external` que únicamente contienen referencias de Git LFS no se utilizarán como entrada del proyecto. Se conservará como fuente el conjunto cartográfico del IGN que se haya descargado y procesado correctamente.
