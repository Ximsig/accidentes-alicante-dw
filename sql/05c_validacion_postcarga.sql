-- APD | Alicante 2023-2024
-- 05c_validacion_postcarga.sql
-- Solo lectura. Ejecutar una vez cargadas DGT, INE y AEMET.
-- No modifica datos ni genera tablas.

-- 1. Inventario de hechos y dimensiones esenciales.
SELECT 'DGT - staging' AS tabla, COUNT(*) AS registros FROM staging.dgt_accidentes_raw
UNION ALL SELECT 'DGT - fact_accidente', COUNT(*) FROM dw.fact_accidente
UNION ALL SELECT 'INE - poblacion', COUNT(*) FROM dw.fact_poblacion_municipal
UNION ALL SELECT 'AEMET - mensual', COUNT(*) FROM dw.fact_clima_mensual
UNION ALL SELECT 'AEMET - normales', COUNT(*) FROM dw.fact_normal_climatologica
UNION ALL SELECT 'INE - municipios + agrupado', COUNT(*) FROM dw.dim_municipio
UNION ALL SELECT 'AEMET - estaciones', COUNT(*) FROM dw.dim_estacion;
-- Esperados: 7645 / 7645 / 282 / 48 / 24 / 142 / 2.

-- 2. Comparacion DGT por anio entre staging y DW.
WITH origen AS (
    SELECT anyo::SMALLINT AS anio, COUNT(*) AS registros_origen
    FROM staging.dgt_accidentes_raw GROUP BY anyo::SMALLINT
), destino AS (
    SELECT a.anio, COUNT(*) AS registros_dw
    FROM dw.fact_accidente f JOIN dw.dim_anio a ON a.id_anio=f.id_anio
    GROUP BY a.anio
)
SELECT COALESCE(o.anio, d.anio) AS anio,
       COALESCE(o.registros_origen, 0) AS origen,
       COALESCE(d.registros_dw, 0) AS dw,
       COALESCE(d.registros_dw, 0) - COALESCE(o.registros_origen, 0) AS diferencia
FROM origen o FULL OUTER JOIN destino d USING (anio)
ORDER BY anio;
-- Esperado: diferencia 0 en 2023 y 2024 (3887 y 3758).

-- 3. Duplicados de la clave natural del accidente (consulta vacia = OK).
SELECT a.anio, f.id_accidente_dgt, COUNT(*) AS veces
FROM dw.fact_accidente f JOIN dw.dim_anio a ON a.id_anio=f.id_anio
GROUP BY a.anio, f.id_accidente_dgt
HAVING COUNT(*) > 1;

-- 4. Accidentes sin municipio individualizado, que NO deben recibir poblacion.
SELECT a.anio, m.codigo_municipio_dgt, COUNT(*) AS accidentes
FROM dw.fact_accidente f
JOIN dw.dim_municipio m ON m.id_municipio=f.id_municipio
JOIN dw.dim_anio a ON a.id_anio=f.id_anio
WHERE m.es_municipio_agrupado
GROUP BY a.anio, m.codigo_municipio_dgt
ORDER BY a.anio;
-- Esperado: 2023: 171, 2024: 209, total: 380.

-- 5. Coherencia numerica declarada frente a categorias (sin corregir el original).
SELECT a.anio, f.id_accidente_dgt, f.total_victimas_24h AS declarado,
       (f.total_mu24h + f.total_hg24h + f.total_hl24h) AS suma_categorias,
       f.total_victimas_24h - (f.total_mu24h + f.total_hg24h + f.total_hl24h) AS diferencia
FROM dw.fact_accidente f
JOIN dw.dim_anio a ON a.id_anio=f.id_anio
WHERE f.total_victimas_24h <> f.total_mu24h + f.total_hg24h + f.total_hl24h
ORDER BY a.anio, f.id_accidente_dgt;
-- Puede devolver una incidencia conocida: documentar en calidad, no ocultarla.

-- 6. Contraste de medidas por anio, en staging y DW.
WITH origen AS (
   SELECT anio, SUM(total_mu24h)::BIGINT mu24,
          SUM(total_mu30df)::BIGINT mu30,
          SUM(total_vehiculos)::BIGINT vehiculos
   FROM staging.v_dgt_accidentes_normalizados GROUP BY anio
), destino AS (
   SELECT a.anio, SUM(f.total_mu24h)::BIGINT mu24,
          SUM(f.total_mu30df)::BIGINT mu30,
          SUM(f.total_vehiculos)::BIGINT vehiculos
   FROM dw.fact_accidente f JOIN dw.dim_anio a ON a.id_anio=f.id_anio
   GROUP BY a.anio
)
SELECT o.anio,
       o.mu24 AS origen_fallecidos_24h, d.mu24 AS dw_fallecidos_24h,
       o.mu30 AS origen_fallecidos_30d, d.mu30 AS dw_fallecidos_30d,
       o.vehiculos AS origen_vehiculos, d.vehiculos AS dw_vehiculos,
       (o.mu24=d.mu24 AND o.mu30=d.mu30 AND o.vehiculos=d.vehiculos) AS medidas_coinciden
FROM origen o JOIN destino d USING (anio)
ORDER BY o.anio;
-- medidas_coinciden = true en ambas filas.

-- 7. Calidad de la cobertura mensual AEMET y ausencia de valores.
SELECT e.indicativo, a.anio,
       COUNT(*) AS meses,
       COUNT(*) FILTER (WHERE c.temperatura_media_c IS NULL) AS meses_sin_temperatura,
       COUNT(*) FILTER (WHERE c.precipitacion_mensual_mm IS NULL) AS meses_sin_precipitacion
FROM dw.fact_clima_mensual c
JOIN dw.dim_estacion e ON e.id_estacion=c.id_estacion
JOIN dw.dim_anio a ON a.id_anio=c.id_anio
GROUP BY e.indicativo, a.anio
ORDER BY e.indicativo, a.anio;
-- Esperado 12 meses por estacion/anio; los NULL son datos ausentes reales.

-- 8. Confirmar que una fila representa un accidente (esperado 7645).
SELECT COUNT(*) AS filas, SUM(numero_accidentes) AS suma_medida_accidentes
FROM dw.fact_accidente;
