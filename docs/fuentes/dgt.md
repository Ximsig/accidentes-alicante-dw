
# Dirección General de Tráfico (DGT)

| Campo | Valor |
|---|---|
| Organismo | Dirección General de Tráfico (DGT), Ministerio del Interior |
| URL | https://datos.gob.es/es/catalogo/e00130502-ficheros-de-microdatos-de-accidentes-con-victimas-2024 |
| Formato | CSV para los microdatos de accidentes y XLSX para el diccionario de variables |
| Periodo cubierto | 2023 y 2024 |
| Granularidad | Un registro por accidente con víctimas. Datos de origen nacional filtrados para la provincia de Alicante (código 03) |
| Frecuencia de actualización | Publicación de nuevos ficheros de microdatos según la disponibilidad de la DGT |
| Licencia / condiciones | Datos públicos reutilizables conforme a las condiciones de reutilización de la información del sector público |
| Fecha de descarga | Nov 13, 2026 |

**Qué aporta al proyecto:**

Es la fuente principal del proyecto y proporciona los microdatos de accidentes de tráfico con víctimas ocurridos en la provincia de Alicante durante 2023 y 2024. Permite analizar la siniestralidad vial desde una perspectiva temporal y territorial, estudiar las características de los accidentes y conocer sus consecuencias en términos de fallecidos y heridos.

**Campos que usamos:**

| Campo original | Descripción | Se usa para |
|---|---|---|
| ID_ACCIDENTE | Identificador del accidente | Identificación individual de cada accidente |
| ANYO | Año del accidente | Análisis de la evolución temporal |
| MES | Mes del accidente | Análisis de la distribución mensual y relación con AEMET |
| DIA_SEMANA | Día de la semana del accidente | Análisis de patrones semanales |
| HORA | Hora del accidente | Análisis de franjas horarias |
| COD_PROVINCIA | Código de provincia | Filtrado de los accidentes de Alicante (03) |
| COD_MUNICIPIO | Código del municipio | Agrupación territorial y enlace con INE e IGN |
| ZONA | Tipo o ámbito de zona del accidente | Análisis de la distribución territorial |
| ZONA_AGRUPADA | Clasificación agrupada de la zona | Agrupación territorial de los accidentes |
| CARRETERA | Identificación de la carretera | Análisis de la localización de los accidentes |
| KM | Punto kilométrico de la carretera | Localización del accidente en la vía |
| TIPO_VIA | Clasificación de la vía | Análisis según el tipo de vía |
| TIPO_ACCIDENTE | Clasificación del accidente | Análisis de la tipología de los accidentes |
| TOTAL_MU24H | Fallecidos contabilizados a 24 horas | Análisis de mortalidad |
| TOTAL_HG24H | Heridos graves contabilizados a 24 horas | Análisis de gravedad |
| TOTAL_HL24H | Heridos leves contabilizados a 24 horas | Análisis de gravedad |
| TOTAL_VICTIMAS_24H | Total de víctimas a 24 horas | Análisis del número de víctimas |
| TOTAL_MU30DF | Fallecidos contabilizados a 30 días | Análisis de mortalidad |
| TOTAL_HG30DF | Heridos graves contabilizados a 30 días | Análisis de gravedad |
| TOTAL_HL30DF | Heridos leves contabilizados a 30 días | Análisis de gravedad |
| TOTAL_VICTIMAS_30DF | Total de víctimas a 30 días | Análisis del número de víctimas |
| TOTAL_VEHICULOS | Número total de vehículos implicados | Análisis de los vehículos implicados |
| CONDICION_FIRME | Estado de la superficie de la vía | Análisis de las condiciones de la carretera |
| CONDICION_ILUMINACION | Condiciones de iluminación | Análisis de la visibilidad y luminosidad |
| CONDICION_METEO | Condiciones meteorológicas indicadas en el accidente | Análisis de las condiciones meteorológicas |
| CONDICION_NIEBLA | Presencia o condición relacionada con niebla | Análisis de las condiciones de visibilidad |
| CONDICION_VIENTO | Condición relacionada con el viento | Análisis de las condiciones meteorológicas |
| TRAZADO_PLANTA | Características del trazado en planta de la vía | Análisis de la configuración de la carretera |

**Limitaciones y problemas de calidad detectados:**

- El fichero no contiene la fecha exacta del accidente. Solo dispone de variables temporales como año, mes, día de la semana y hora.
- La ausencia del día exacto impide realizar análisis diarios y relacionar directamente cada accidente con las condiciones meteorológicas registradas en una fecha concreta.
- Los municipios de menos de 5.000 habitantes aparecen agrupados mediante el código `00000`, que no representa un municipio geográfico preciso.
- Los registros con municipio `00000` no deben asociarse a ningún municipio concreto ni recibir datos de población del INE.
- Las medidas de fallecidos y heridos a 24 horas y a 30 días deben mantenerse separadas, ya que representan periodos de contabilización diferentes.
- Es necesario conservar los ceros iniciales de los códigos municipales para evitar errores en los cruces con otras fuentes.

**Cómo se enlaza con las demás fuentes:**

- Con INE: mediante el código de municipio, relacionando los accidentes con la población municipal de 2023 y 2024. Los registros con código `00000` quedan excluidos de este cruce.
- Con AEMET: mediante el año y el mes, comparando los accidentes agregados por periodo con las estadísticas meteorológicas mensuales. No es posible establecer una relación meteorológica para cada accidente individual.
- Con IGN: mediante el código municipal, para asociar los accidentes agregados por municipio con las geometrías de los límites administrativos y representarlos en mapas.
