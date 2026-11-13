# Fuentes y estado real de los datos

**Ámbito de análisis:** provincia de Alicante. **Periodo principal:** 2023 y 2024.

| Fuente | Origen | Uso y granularidad | Disponibilidad en este paquete |
|---|---|---|---|
| DGT | https://datos.gob.es/es/catalogo/e00130502-ficheros-de-microdatos-de-accidentes-con-victimas-2024 | Un accidente con víctimas, origen nacional, filtrado por provincia 03 | CSV de Alicante 2023–2024, por año y conjunto; diccionario XLSX |
| INE | https://www.ine.es/jaxiT3/Tabla.htm?t=2856 | Población por municipio y año | XLSX fuente 2856 y CSV transformado 2023–2024 |
| AEMET | https://www.aemet.es/es/datos_abiertos/estadisticas/estadistica_meteorofenologicas | Estadísticas de estación, año y mes | ZIP 2023, ZIP 2024 y CSV procesados; algunas celdas pueden estar vacías |
| IGN / CNIG | https://centrodedescargas.cnig.es/CentroDescargas/limites-municipales-provinciales-autonomicos | Límites administrativos 2023 y 2024 | **No incluidos**: GeoPackage nacionales grandes descargados por usuario, falta recortar Alicante |

## Notas de calidad y modelado

- El fichero DGT no contiene la fecha exacta del accidente: solo variables temporales como año, mes, día de la semana y hora. Por tanto, AEMET **no** debe asociarse como tiempo real de cada accidente.
- El campo de municipio agrupado `00000` no representa un municipio geográfico preciso. Evitar asignarle población de INE.
- Las medidas de fallecidos y heridos a 24 horas y a 30 días se mantienen separadas.
- La climatología normal de AEMET 1991–2020 representa una referencia estadística, no observaciones de accidentes.
- Validar códigos y jerarquías antes de cargar dimensiones y hechos. La codificación de municipio debe conservar los ceros iniciales.
- Los ZIP de AEMET contienen archivos anidados. Los CSV de `data/processed/aemet` son un subconjunto normalizado para uso inicial.
- Mantener originales por procedencia para reproducibilidad. Los ficheros procesados no reemplazan el flujo ETL de Pentaho.
