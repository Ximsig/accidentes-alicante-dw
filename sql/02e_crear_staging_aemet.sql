-- APD Alicante | 02e_crear_staging_aemet.sql
-- Ejecutar en la base accidentes_alicante, despues de 01_crear_esquema.sql.
-- Las columnas son TEXTO a proposito: se validan y convierten en el script 02f.
-- No borra ningun dato existente ni ejecuta importaciones automaticamente.

CREATE SCHEMA IF NOT EXISTS staging;

-- Importar aqui: AEMET_PROCESADO_ALICANTE_METEO_MENSUAL_ESTACIONES_2023_2024.csv
CREATE TABLE IF NOT EXISTS staging.aemet_mensual_raw (
    anio TEXT,
    mes TEXT,
    indicativo TEXT,
    estacion TEXT,
    precipitacion_mensual_mm TEXT,
    temperatura_media_c TEXT,
    media_maximas_c TEXT,
    media_minimas_c TEXT,
    dias_lluvia TEXT,
    dias_niebla TEXT,
    dias_tormenta TEXT,
    humedad_relativa_pct TEXT,
    viento_medio_valor_original TEXT,
    precipitacion_diaria_maxima_original TEXT,
    fuente TEXT
);

-- Importar aqui: AEMET_PROCESADO_ALICANTE_NORMALES_CLIMATICAS_1991_2020.csv
CREATE TABLE IF NOT EXISTS staging.aemet_normales_raw (
    mes TEXT,
    indicativo TEXT,
    estacion TEXT,
    precipitacion_media_historica_mm TEXT,
    temperatura_media_historica_c TEXT,
    dias_lluvia_media_historica TEXT,
    fuente TEXT
);

SELECT 'aemet_mensual_raw' AS tabla, COUNT(*) AS filas FROM staging.aemet_mensual_raw
UNION ALL
SELECT 'aemet_normales_raw', COUNT(*) FROM staging.aemet_normales_raw;
