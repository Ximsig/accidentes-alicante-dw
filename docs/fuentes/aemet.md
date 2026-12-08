
# Agencia Estatal de Meteorología (AEMET)

| Campo | Valor |
|---|---|
| Organismo | Agencia Estatal de Meteorología (AEMET), Ministerio para la Transición Ecológica y el Reto Demográfico |
| URL | https://www.aemet.es/es/datos_abiertos/estadisticas/estadistica_meteorofenologicas |
| Formato | Archivos ZIP originales de 2023 y 2024 con archivos anidados y CSV procesados y normalizados |
| Periodo cubierto | 2023 y 2024 |
| Granularidad | Estadísticas meteorológicas por estación meteorológica, año y mes |
| Frecuencia de actualización | Según la publicación de estadísticas meteorológicas de AEMET |
| Licencia / condiciones | Datos abiertos de AEMET, sujetos a sus condiciones de reutilización y atribución |
| Fecha de descarga | Nov 13, 2026 |

**Qué aporta al proyecto:**

Proporciona información meteorológica de las estaciones disponibles para la provincia de Alicante durante 2023 y 2024. Permite estudiar las condiciones climáticas mensuales y analizar posibles relaciones entre las variables meteorológicas y la evolución mensual de los accidentes de tráfico.

**Campos que usamos:**

| Campo original | Descripción | Se usa para |
|---|---|---|
| anio | Año al que corresponden los datos meteorológicos | Comparación temporal con los accidentes |
| mes | Mes al que corresponden los datos meteorológicos | Relación temporal con los accidentes de la DGT |
| indicativo | Código identificador de la estación meteorológica | Identificación de la estación |
| estacion | Nombre de la estación meteorológica | Identificación y diferenciación de las estaciones |
| precipitacion_mensual_mm | Precipitación acumulada durante el mes, expresada en milímetros | Análisis de las precipitaciones |
| temperatura_media_c | Temperatura media mensual en grados Celsius | Análisis de las condiciones térmicas |
| media_maximas_c | Media mensual de las temperaturas máximas, en grados Celsius | Análisis de las temperaturas máximas |
| media_minimas_c | Media mensual de las temperaturas mínimas, en grados Celsius | Análisis de las temperaturas mínimas |
| dias_lluvia | Número de días de lluvia durante el mes | Análisis de la frecuencia de lluvia |
| dias_niebla | Número de días de niebla durante el mes | Análisis de las condiciones de visibilidad |
| dias_tormenta | Número de días de tormenta durante el mes | Análisis de las condiciones meteorológicas |
| humedad_relativa_pct | Humedad relativa mensual expresada en porcentaje | Análisis de la humedad ambiental |
| viento_medio_valor_original | Valor original de la variable de viento medio procedente del fichero de AEMET | Conservación y análisis de la información de viento, según su definición original |
| precipitacion_diaria_maxima_original | Valor original de la precipitación diaria máxima, incluyendo la referencia temporal disponible | Análisis de episodios de precipitación intensa |
| fuente | Nombre del archivo original del que proceden los datos | Trazabilidad y control de procedencia de la información |

**Limitaciones y problemas de calidad detectados:**

- Los datos meteorológicos tienen granularidad mensual y están asociados a estaciones meteorológicas, no a accidentes individuales.
- Únicamente se dispone de dos estaciones meteorológicas para representar las condiciones meteorológicas de toda la provincia de Alicante.
- Las estaciones no representan necesariamente las condiciones meteorológicas de todos los municipios de la provincia.
- Los datos no pueden asociarse como condiciones meteorológicas reales de cada accidente, ya que la DGT no proporciona la fecha exacta del accidente.
- Algunas celdas de los ficheros pueden estar vacías, por lo que es necesario identificar y tratar los valores ausentes durante el procesamiento.
- Los archivos ZIP originales contienen archivos anidados. Los CSV de `data/processed/aemet` constituyen un subconjunto normalizado para su uso inicial y no sustituyen los datos originales.
- La climatología normal de AEMET correspondiente al periodo 1991-2020 representa una referencia estadística y no observaciones meteorológicas de los accidentes de 2023 y 2024.

**Cómo se enlaza con las demás fuentes:**

- Con DGT: mediante el año y el mes, comparando los accidentes agregados mensualmente con las estadísticas meteorológicas de las estaciones disponibles.
- Con INE: no existe un enlace directo necesario. La información demográfica permite contextualizar los resultados territoriales.
- Con IGN: mediante la localización geográfica de las estaciones meteorológicas, que permite contextualizar espacialmente la información climática.
