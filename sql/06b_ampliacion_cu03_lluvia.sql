-- ============================================================================
-- APD | Accidentes con victimas en Alicante, 2023-2024
-- 06b_ampliacion_cu03_lluvia.sql | PostgreSQL 18 | SOLO LECTURA
-- Ampliacion CU03: lluvia observada por DGT y contexto mensual de AEMET.
--
-- CUIDADO METODOLOGICO:
-- * DGT: meteorologia en el momento del accidente; provincia de Alicante.
-- * AEMET: dias con lluvia/precipitacion de una ESTACION, NO de toda la provincia.
-- * DGT no incluye el dia del mes: no existe enlace accidente-dia lluvioso.
-- * No se dispone de vehiculos-km ni horas de circulacion bajo cada condicion.
-- * Las proporciones siguientes NO estiman el riesgo de sufrir un accidente.
-- * NULL en dias_lluvia no debe convertirse en cero.
-- ============================================================================

-- A. Accidentes bajo lluvia y gravedad por anio (DGT: 3=debil, 4=fuerte).
-- RESULTADO ESPERADO: 2023=3887 accidentes, 90 bajo lluvia;
--                     2024=3758 accidentes, 107 bajo lluvia.
SELECT
    y.anio,
    COUNT(*) AS accidentes_totales,
    COUNT(*) FILTER (WHERE amb.condicion_meteo IN (3, 4)) AS accidentes_bajo_lluvia,
    ROUND(
        100.0 * COUNT(*) FILTER (WHERE amb.condicion_meteo IN (3, 4))
        / NULLIF(COUNT(*), 0), 2
    ) AS porcentaje_accidentes_bajo_lluvia,
    COUNT(*) FILTER (WHERE amb.condicion_meteo IN (1, 2))
        AS accidentes_despejado_o_nublado,
    COUNT(*) FILTER (
        WHERE amb.condicion_meteo IN (3, 4)
          AND f.gravedad_30df = 'mortal'
    ) AS accidentes_mortales_bajo_lluvia_30d,
    ROUND(
        100.0 * COUNT(*) FILTER (
            WHERE amb.condicion_meteo IN (3, 4)
              AND f.gravedad_30df = 'mortal'
        ) / NULLIF(
            COUNT(*) FILTER (WHERE amb.condicion_meteo IN (3, 4)), 0
        ), 2
    ) AS porcentaje_mortales_dentro_de_lluvia
FROM dw.fact_accidente AS f
JOIN dw.dim_anio AS y ON y.id_anio = f.id_anio
JOIN dw.dim_ambiente AS amb ON amb.id_ambiente = f.id_ambiente
GROUP BY y.anio
ORDER BY y.anio;


-- B. Dias lluviosos, cobertura, precipitacion y referencia historica AEMET.
-- Se muestran AMBAS estaciones, pero cada una representa su propio emplazamiento.
-- Para la estacion 8025 hay meses con dias_lluvia NULL: su suma es PARCIAL.
-- Por ello, el porcentaje anual SOLO se calcula si estan los 12 meses.
SELECT
    e.indicativo,
    e.nombre_estacion,
    y.anio,
    COUNT(*) AS meses_registrados,
    COUNT(c.dias_lluvia) AS meses_con_dias_lluvia,
    SUM(c.dias_lluvia) AS dias_lluvia_observados,
    CASE
        WHEN COUNT(c.dias_lluvia) = 12 THEN
            ROUND(
                100.0 * SUM(c.dias_lluvia)
                / NULLIF(
                    MAKE_DATE(y.anio + 1, 1, 1) - MAKE_DATE(y.anio, 1, 1), 0
                ), 2
            )
        ELSE NULL
    END AS porcentaje_dias_lluvia_anual_completo,
    ROUND(SUM(c.precipitacion_mensual_mm), 2) AS precipitacion_anual_mm,
    ROUND(SUM(n.dias_lluvia_media_historica), 2)
        AS dias_lluvia_anuales_normales_1991_2020,
    ROUND(SUM(n.precipitacion_media_historica_mm), 2)
        AS precipitacion_anual_normal_1991_2020_mm
FROM dw.fact_clima_mensual AS c
JOIN dw.dim_estacion AS e ON e.id_estacion = c.id_estacion
JOIN dw.dim_anio AS y ON y.id_anio = c.id_anio
JOIN dw.fact_normal_climatologica AS n
  ON n.id_estacion = c.id_estacion
 AND n.id_mes = c.id_mes
 AND n.periodo_referencia = '1991-2020'
GROUP BY e.indicativo, e.nombre_estacion, y.anio
ORDER BY e.indicativo, y.anio;


-- C. Comparativa MENSUAL descriptiva (24 meses, UNA estacion: 8019).
-- El porcentaje de accidentes bajo lluvia (DGT) NO tiene el mismo denominador
-- que el porcentaje de dias lluviosos (AEMET). No restarlos ni dividirlos entre si
-- para afirmar que existe mayor o menor riesgo por lluvia.
WITH dgt_mensual AS (
    SELECT
        f.id_anio,
        f.id_mes,
        COUNT(*) AS accidentes_provinciales,
        COUNT(*) FILTER (WHERE amb.condicion_meteo IN (3, 4))
            AS accidentes_provinciales_bajo_lluvia
    FROM dw.fact_accidente AS f
    JOIN dw.dim_ambiente AS amb ON amb.id_ambiente = f.id_ambiente
    GROUP BY f.id_anio, f.id_mes
)
SELECT
    y.anio,
    m.numero_mes AS mes,
    d.accidentes_provinciales,
    d.accidentes_provinciales_bajo_lluvia,
    ROUND(
        100.0 * d.accidentes_provinciales_bajo_lluvia
        / NULLIF(d.accidentes_provinciales, 0), 2
    ) AS pct_accidentes_bajo_lluvia_dgt,
    e.indicativo AS estacion_aemet,
    c.dias_lluvia AS dias_lluvia_estacion,
    ROUND(
        100.0 * c.dias_lluvia
        / EXTRACT(DAY FROM (
            MAKE_DATE(y.anio, m.numero_mes, 1) + INTERVAL '1 month' - INTERVAL '1 day'
        )), 2
    ) AS pct_dias_lluvia_en_estacion,
    c.precipitacion_mensual_mm AS precipitacion_estacion_mm
FROM dgt_mensual AS d
JOIN dw.dim_anio AS y ON y.id_anio = d.id_anio
JOIN dw.dim_mes AS m ON m.id_mes = d.id_mes
JOIN dw.dim_estacion AS e ON e.indicativo = '8019'
JOIN dw.fact_clima_mensual AS c
  ON c.id_estacion = e.id_estacion
 AND c.id_anio = d.id_anio
 AND c.id_mes = d.id_mes
ORDER BY y.anio, m.numero_mes;


-- D. Contraste mensual de lluvia en 8019 con el periodo historico 1991-2020.
-- Interpretable como contexto climatologico, no como exposicion al trafico.
SELECT
    y.anio,
    m.numero_mes AS mes,
    e.indicativo,
    c.dias_lluvia,
    n.dias_lluvia_media_historica AS dias_lluvia_media_1991_2020,
    ROUND(
        c.dias_lluvia - n.dias_lluvia_media_historica, 2
    ) AS diferencia_dias_lluvia,
    c.precipitacion_mensual_mm,
    n.precipitacion_media_historica_mm,
    ROUND(
        c.precipitacion_mensual_mm - n.precipitacion_media_historica_mm, 2
    ) AS diferencia_precipitacion_mm
FROM dw.fact_clima_mensual AS c
JOIN dw.dim_estacion AS e ON e.id_estacion = c.id_estacion
JOIN dw.dim_anio AS y ON y.id_anio = c.id_anio
JOIN dw.dim_mes AS m ON m.id_mes = c.id_mes
JOIN dw.fact_normal_climatologica AS n
  ON n.id_estacion = c.id_estacion
 AND n.id_mes = c.id_mes
 AND n.periodo_referencia = '1991-2020'
WHERE e.indicativo = '8019'
ORDER BY y.anio, m.numero_mes;
