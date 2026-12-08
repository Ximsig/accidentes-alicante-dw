# Instituto Nacional de Estadística (INE)

| Campo | Valor |
|---|---|
| Organismo | Instituto Nacional de Estadística (INE) |
| URL | https://www.ine.es/jaxiT3/Tabla.htm?t=2856 |
| Formato | XLSX original de la tabla 2856 y CSV transformado para el procesamiento del proyecto |
| Periodo cubierto | 2023 y 2024 |
| Granularidad | Población por municipio y año |
| Frecuencia de actualización | Anual |
| Licencia / condiciones | Información estadística pública reutilizable conforme a las condiciones de reutilización del INE |
| Fecha de descarga | Nov 13, 2026 |

**Qué aporta al proyecto:**

Proporciona información sobre la población de los municipios de la provincia de Alicante durante 2023 y 2024. Permite contextualizar los datos de accidentes de tráfico en función del tamaño de cada municipio y realizar comparaciones territoriales. También permite calcular indicadores relativos, como el número de accidentes por cada 10.000 habitantes, evitando que los municipios más poblados destaquen únicamente por su tamaño.

**Campos que usamos:**

| Campo original | Descripción | Se usa para |
|---|---|---|
| Código de municipio | Identificador del municipio | Relación con los datos de accidentes y las geometrías municipales |
| Municipio | Nombre del municipio | Identificación territorial |
| Año | Año de referencia de los datos de población | Comparación con los accidentes de 2023 y 2024 |
| Población total | Número de habitantes del municipio | Contextualización de los accidentes y cálculo de indicadores por habitante |

**Limitaciones y problemas de calidad detectados:**

- Los datos de población tienen una granularidad anual y no reflejan las variaciones demográficas a lo largo de cada año.
- La población municipal no representa necesariamente el número de personas que se encuentran en el municipio en el momento de producirse un accidente.
- Los registros de la DGT con código de municipio `00000` no representan un municipio geográfico preciso, por lo que no deben asociarse a una población concreta del INE.
- Es necesario conservar los ceros iniciales de los códigos municipales para evitar errores en los cruces entre fuentes.
- Es necesario validar los códigos y las jerarquías municipales antes de integrar los datos en el modelo del proyecto.

**Cómo se enlaza con las demás fuentes:**

- Con DGT: mediante el código municipal, relacionando los accidentes con la población correspondiente a cada municipio y año. Se excluyen del cruce los registros identificados con el código `00000`.
- Con IGN: mediante el código municipal, asociando la población de cada municipio a su correspondiente geometría territorial.
- Con AEMET: no existe un enlace directo necesario. Los datos demográficos permiten contextualizar los análisis de siniestralidad y las comparaciones territoriales.
