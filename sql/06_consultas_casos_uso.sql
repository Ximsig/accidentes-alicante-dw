-- APD | Alicante 2023-2024
-- 06_consultas_casos_uso.sql | consultas SOLO LECTURA para la memoria y visualizaciones
-- Basadas en el esquema dw construido y el diccionario DGT.
-- IMPORTANTE: numero de accidentes NO es una tasa de riesgo sin exposicion al trafico.

-- CU01: Municipios con mas accidentes, sin repartir el codigo agrupado 00000.
SELECT m.codigo_ine, m.nombre_municipio,
       COUNT(*) AS accidentes,
       SUM(f.total_mu30df) AS fallecidos_30_dias,
       SUM(f.total_hg30df) AS heridos_graves_30_dias
FROM dw.fact_accidente f
JOIN dw.dim_municipio m ON m.id_municipio=f.id_municipio
WHERE NOT m.es_municipio_agrupado
GROUP BY m.codigo_ine, m.nombre_municipio
ORDER BY accidentes DESC, m.nombre_municipio
LIMIT 20;

-- CU01 ampliado: accidentes por 10 000 residentes, mismo municipio y anio.
-- Descriptivo, NO mide el riesgo por vehiculo-km ni incluye poblacion flotante.
WITH accidentes_anuales AS (
    SELECT f.id_municipio, f.id_anio, COUNT(*) AS accidentes
    FROM dw.fact_accidente f
    JOIN dw.dim_municipio m ON m.id_municipio=f.id_municipio
    WHERE NOT m.es_municipio_agrupado
    GROUP BY f.id_municipio, f.id_anio
)
SELECT y.anio, m.codigo_ine, m.nombre_municipio,
       aa.accidentes, p.poblacion_total,
       ROUND(10000.0 * aa.accidentes / NULLIF(p.poblacion_total, 0), 2)
         AS accidentes_por_10000_habitantes
FROM accidentes_anuales aa
JOIN dw.fact_poblacion_municipal p
  ON p.id_municipio=aa.id_municipio AND p.id_anio=aa.id_anio
JOIN dw.dim_municipio m ON m.id_municipio=aa.id_municipio
JOIN dw.dim_anio y ON y.id_anio=aa.id_anio
ORDER BY y.anio, accidentes_por_10000_habitantes DESC;

-- CU02: mapa de calor por dia de la semana y hora.
SELECT ds.numero_dia, ds.nombre_dia, h.hora, h.franja_horaria,
       COUNT(*) AS accidentes
FROM dw.fact_accidente f
JOIN dw.dim_dia_semana ds ON ds.id_dia_semana=f.id_dia_semana
JOIN dw.dim_hora h ON h.id_hora=f.id_hora
GROUP BY ds.numero_dia, ds.nombre_dia, h.hora, h.franja_horaria
ORDER BY ds.numero_dia, h.hora;

-- CU03: meteorologia DGT registrada en el momento del siniestro y gravedad.
-- Las etiquetas corresponden al diccionario oficial aportado por el grupo.
SELECT amb.condicion_meteo AS codigo_meteo,
       CASE amb.condicion_meteo
          WHEN 1 THEN 'Despejado'
          WHEN 2 THEN 'Nublado'
          WHEN 3 THEN 'Lluvia debil'
          WHEN 4 THEN 'Lluvia fuerte'
          WHEN 5 THEN 'Granizando'
          WHEN 6 THEN 'Nevando'
          WHEN 7 THEN 'Se desconoce'
          WHEN 999 THEN 'Sin especificar'
          ELSE 'No informado'
       END AS meteorologia,
       COUNT(*) AS accidentes,
       COUNT(*) FILTER (WHERE f.gravedad_30df='mortal') AS accidentes_mortales_30d,
       COUNT(*) FILTER (WHERE f.gravedad_30df='grave') AS accidentes_graves_30d,
       ROUND(100.0 * COUNT(*) FILTER (WHERE f.gravedad_30df='mortal')
             / NULLIF(COUNT(*),0), 2) AS porcentaje_accidentes_mortales_30d
FROM dw.fact_accidente f
JOIN dw.dim_ambiente amb ON amb.id_ambiente=f.id_ambiente
GROUP BY amb.condicion_meteo
ORDER BY accidentes DESC;

-- CU04: comparar zona urbana e interurbana (DGT: 1 interurbana; 2 urbana).
SELECT v.zona_agrupada,
       CASE v.zona_agrupada WHEN 1 THEN 'Interurbana'
            WHEN 2 THEN 'Urbana' ELSE 'Desconocida' END AS zona,
       COUNT(*) AS accidentes,
       SUM(f.total_mu30df) AS fallecidos_30_dias,
       COUNT(*) FILTER (WHERE f.gravedad_30df='mortal') AS accidentes_mortales_30d,
       ROUND(100.0 * COUNT(*) FILTER (WHERE f.gravedad_30df='mortal')
             / NULLIF(COUNT(*),0), 2) AS porcentaje_accidentes_mortales_30d
FROM dw.fact_accidente f
JOIN dw.dim_via v ON v.id_via=f.id_via
GROUP BY v.zona_agrupada
ORDER BY v.zona_agrupada;

-- CU05: iluminacion y gravedad. No inferir causalidad.
SELECT amb.condicion_iluminacion AS codigo_iluminacion,
       f.gravedad_30df,
       COUNT(*) AS accidentes
FROM dw.fact_accidente f
JOIN dw.dim_ambiente amb ON amb.id_ambiente=f.id_ambiente
GROUP BY amb.condicion_iluminacion, f.gravedad_30df
ORDER BY amb.condicion_iluminacion, f.gravedad_30df;

-- CU06: evolucion 2023 vs 2024.
WITH resumen AS (
    SELECT a.anio, COUNT(*)::BIGINT AS accidentes,
           SUM(f.total_mu30df)::BIGINT AS fallecidos_30_dias,
           SUM(f.total_hg30df)::BIGINT AS heridos_graves_30_dias
    FROM dw.fact_accidente f
    JOIN dw.dim_anio a ON a.id_anio=f.id_anio
    GROUP BY a.anio
)
SELECT anio, accidentes, fallecidos_30_dias, heridos_graves_30_dias,
       ROUND(100.0 * (accidentes - LAG(accidentes) OVER (ORDER BY anio))
             / NULLIF(LAG(accidentes) OVER (ORDER BY anio),0), 2)
             AS variacion_pct_respecto_anio_anterior
FROM resumen
ORDER BY anio;

-- AEMET (contexto): precipitacion mensual por estacion, junto al TOTAL
-- PROVINCIAL de accidentes de ese mes. NO se atribuye esa lluvia a cada siniestro.
WITH accidentes_mes AS (
    SELECT f.id_anio, f.id_mes, COUNT(*) AS accidentes_provinciales
    FROM dw.fact_accidente f
    GROUP BY f.id_anio, f.id_mes
)
SELECT y.anio, m.numero_mes, e.indicativo, e.nombre_estacion,
       c.precipitacion_mensual_mm, c.temperatura_media_c,
       am.accidentes_provinciales
FROM dw.fact_clima_mensual c
JOIN dw.dim_estacion e ON e.id_estacion=c.id_estacion
JOIN dw.dim_anio y ON y.id_anio=c.id_anio
JOIN dw.dim_mes m ON m.id_mes=c.id_mes
LEFT JOIN accidentes_mes am ON am.id_anio=c.id_anio AND am.id_mes=c.id_mes
ORDER BY y.anio, m.numero_mes, e.indicativo;

-- AEMET (contexto): anomalía mensual frente a normales 1991-2020.
SELECT e.indicativo, y.anio, m.numero_mes,
       c.temperatura_media_c, n.temperatura_media_historica_c,
       c.temperatura_media_c-n.temperatura_media_historica_c AS anomalia_temperatura_c,
       c.precipitacion_mensual_mm, n.precipitacion_media_historica_mm,
       c.precipitacion_mensual_mm-n.precipitacion_media_historica_mm
          AS desviacion_precipitacion_mm
FROM dw.fact_clima_mensual c
JOIN dw.fact_normal_climatologica n
  ON n.id_estacion=c.id_estacion AND n.id_mes=c.id_mes
  AND n.periodo_referencia='1991-2020'
JOIN dw.dim_estacion e ON e.id_estacion=c.id_estacion
JOIN dw.dim_anio y ON y.id_anio=c.id_anio
JOIN dw.dim_mes m ON m.id_mes=c.id_mes
ORDER BY e.indicativo, y.anio, m.numero_mes;
