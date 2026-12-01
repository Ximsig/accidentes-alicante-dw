-- APD Alicante | 02f_cargar_aemet.sql
-- Ejecutar DESPUES de importar correctamente ambos CSV a staging.
-- Requisitos: dimensiones y hechos creados (02,03,04) y tiempo cargado (02b).
-- Conserva los valores ausentes como NULL; NO los convierte a cero.
-- Reejecutable en dw (ON CONFLICT actualiza las filas existentes).
-- Granularidad: 1 registro por estacion-anio-mes / 1 normal por estacion-mes.

BEGIN;

-- 1. Validacion de los datos de entrada antes de modificar dw.
DO $$
DECLARE
    n_mensual INTEGER;
    n_normal INTEGER;
    n_estaciones INTEGER;
BEGIN
    SELECT COUNT(*) INTO n_mensual FROM staging.aemet_mensual_raw;
    SELECT COUNT(*) INTO n_normal FROM staging.aemet_normales_raw;
    SELECT COUNT(DISTINCT btrim(indicativo)) INTO n_estaciones
    FROM staging.aemet_mensual_raw;

    IF n_mensual <> 48 OR n_normal <> 24 OR n_estaciones <> 2 THEN
        RAISE EXCEPTION 'AEMET staging incompleto o duplicado: mensual=% (48), normales=% (24), estaciones=% (2)',
            n_mensual, n_normal, n_estaciones;
    END IF;

    IF EXISTS (
        SELECT 1 FROM staging.aemet_mensual_raw
        WHERE anio IS NULL OR btrim(anio) NOT IN ('2023','2024')
           OR mes IS NULL OR btrim(mes) !~ '^([1-9]|1[0-2])$'
           OR indicativo IS NULL OR btrim(indicativo) NOT IN ('8025', '8019')
           OR estacion IS NULL OR btrim(estacion) = ''
    ) THEN
        RAISE EXCEPTION 'AEMET mensual: alguna clave (anio, mes, estacion) es invalida';
    END IF;

    IF EXISTS (
        SELECT 1 FROM staging.aemet_normales_raw
        WHERE mes IS NULL OR btrim(mes) !~ '^([1-9]|1[0-2])$'
           OR indicativo IS NULL OR btrim(indicativo) NOT IN ('8025', '8019')
           OR estacion IS NULL OR btrim(estacion) = ''
    ) THEN
        RAISE EXCEPTION 'AEMET normales: alguna clave (mes, estacion) es invalida';
    END IF;

    IF EXISTS (
        SELECT 1 FROM staging.aemet_mensual_raw
        GROUP BY btrim(indicativo), btrim(anio), btrim(mes)
        HAVING COUNT(*) > 1
    ) OR EXISTS (
        SELECT 1 FROM staging.aemet_normales_raw
        GROUP BY btrim(indicativo), btrim(mes)
        HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'AEMET staging: duplicados en las claves de los hechos';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM staging.aemet_mensual_raw AS r
        CROSS JOIN LATERAL (VALUES
            (r.precipitacion_mensual_mm), (r.temperatura_media_c),
            (r.media_maximas_c), (r.media_minimas_c),
            (r.dias_lluvia), (r.dias_niebla), (r.dias_tormenta),
            (r.humedad_relativa_pct)
        ) AS v(valor)
        WHERE NULLIF(btrim(v.valor), '') IS NOT NULL
          AND btrim(v.valor) !~ '^-?[0-9]+(\.[0-9]+)?$'
    ) OR EXISTS (
        SELECT 1
        FROM staging.aemet_normales_raw AS r
        CROSS JOIN LATERAL (VALUES
            (r.precipitacion_media_historica_mm),
            (r.temperatura_media_historica_c),
            (r.dias_lluvia_media_historica)
        ) AS v(valor)
        WHERE NULLIF(btrim(v.valor), '') IS NOT NULL
          AND btrim(v.valor) !~ '^-?[0-9]+(\.[0-9]+)?$'
    ) THEN
        RAISE EXCEPTION 'AEMET: hay valores numericos con formato no esperado';
    END IF;

    IF (SELECT COUNT(*) FROM dw.dim_anio WHERE anio IN (2023,2024)) <> 2
       OR (SELECT COUNT(*) FROM dw.dim_mes) <> 12 THEN
        RAISE EXCEPTION 'Faltan los anos o los meses de 02b en las dimensiones';
    END IF;
END $$;

-- 2. Estaciones de AEMET: actualizar nombres, nunca sobrescribir coordenadas.
INSERT INTO dw.dim_estacion (indicativo, nombre_estacion)
SELECT DISTINCT ON (indicativo) indicativo, estacion
FROM (
    SELECT btrim(indicativo) AS indicativo, btrim(estacion) AS estacion
    FROM staging.aemet_mensual_raw
    UNION ALL
    SELECT btrim(indicativo), btrim(estacion)
    FROM staging.aemet_normales_raw
) AS s
ORDER BY indicativo, estacion
ON CONFLICT (indicativo) DO UPDATE
SET nombre_estacion = EXCLUDED.nombre_estacion;

-- 3. Climatologia mensual (2023 y 2024).
INSERT INTO dw.fact_clima_mensual (
    id_estacion, id_anio, id_mes,
    precipitacion_mensual_mm, temperatura_media_c,
    media_maximas_c, media_minimas_c,
    dias_lluvia, dias_niebla, dias_tormenta, humedad_relativa_pct,
    viento_medio_valor_original, precipitacion_diaria_maxima_original, fuente
)
SELECT
    e.id_estacion, a.id_anio, m.id_mes,
    NULLIF(btrim(r.precipitacion_mensual_mm),'')::NUMERIC(9,2),
    NULLIF(btrim(r.temperatura_media_c),'')::NUMERIC(6,2),
    NULLIF(btrim(r.media_maximas_c),'')::NUMERIC(6,2),
    NULLIF(btrim(r.media_minimas_c),'')::NUMERIC(6,2),
    NULLIF(btrim(r.dias_lluvia),'')::SMALLINT,
    NULLIF(btrim(r.dias_niebla),'')::SMALLINT,
    NULLIF(btrim(r.dias_tormenta),'')::SMALLINT,
    NULLIF(btrim(r.humedad_relativa_pct),'')::NUMERIC(5,2),
    NULLIF(btrim(r.viento_medio_valor_original),''),
    NULLIF(btrim(r.precipitacion_diaria_maxima_original),''),
    NULLIF(btrim(r.fuente),'')
FROM staging.aemet_mensual_raw AS r
JOIN dw.dim_estacion AS e ON e.indicativo = btrim(r.indicativo)
JOIN dw.dim_anio AS a ON a.anio = btrim(r.anio)::SMALLINT
JOIN dw.dim_mes AS m ON m.numero_mes = btrim(r.mes)::SMALLINT
ON CONFLICT (id_estacion,id_anio,id_mes) DO UPDATE SET
    precipitacion_mensual_mm = EXCLUDED.precipitacion_mensual_mm,
    temperatura_media_c = EXCLUDED.temperatura_media_c,
    media_maximas_c = EXCLUDED.media_maximas_c,
    media_minimas_c = EXCLUDED.media_minimas_c,
    dias_lluvia = EXCLUDED.dias_lluvia,
    dias_niebla = EXCLUDED.dias_niebla,
    dias_tormenta = EXCLUDED.dias_tormenta,
    humedad_relativa_pct = EXCLUDED.humedad_relativa_pct,
    viento_medio_valor_original = EXCLUDED.viento_medio_valor_original,
    precipitacion_diaria_maxima_original = EXCLUDED.precipitacion_diaria_maxima_original,
    fuente = EXCLUDED.fuente;

-- 4. Normales climatologicas, referencia 1991-2020.
INSERT INTO dw.fact_normal_climatologica (
    id_estacion, id_mes, periodo_referencia,
    precipitacion_media_historica_mm,
    temperatura_media_historica_c,
    dias_lluvia_media_historica, fuente
)
SELECT
    e.id_estacion, m.id_mes, '1991-2020',
    NULLIF(btrim(r.precipitacion_media_historica_mm),'')::NUMERIC(9,2),
    NULLIF(btrim(r.temperatura_media_historica_c),'')::NUMERIC(6,2),
    NULLIF(btrim(r.dias_lluvia_media_historica),'')::NUMERIC(6,2),
    NULLIF(btrim(r.fuente),'')
FROM staging.aemet_normales_raw AS r
JOIN dw.dim_estacion AS e ON e.indicativo = btrim(r.indicativo)
JOIN dw.dim_mes AS m ON m.numero_mes = btrim(r.mes)::SMALLINT
ON CONFLICT (id_estacion,id_mes,periodo_referencia) DO UPDATE SET
    precipitacion_media_historica_mm = EXCLUDED.precipitacion_media_historica_mm,
    temperatura_media_historica_c = EXCLUDED.temperatura_media_historica_c,
    dias_lluvia_media_historica = EXCLUDED.dias_lluvia_media_historica,
    fuente = EXCLUDED.fuente;

-- 5. Asegurar recuentos cargados antes de confirmar transaccion.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM dw.dim_estacion) <> 2
       OR (SELECT COUNT(*) FROM dw.fact_clima_mensual) <> 48
       OR (SELECT COUNT(*) FROM dw.fact_normal_climatologica) <> 24 THEN
        RAISE EXCEPTION 'Recuentos AEMET incorrectos: no se confirma la transaccion';
    END IF;
END $$;

COMMIT;

-- 6. Resumen final.
SELECT 'staging_aemet_mensual' AS tabla, COUNT(*) AS filas FROM staging.aemet_mensual_raw
UNION ALL
SELECT 'staging_aemet_normales', COUNT(*) FROM staging.aemet_normales_raw
UNION ALL
SELECT 'dim_estacion', COUNT(*) FROM dw.dim_estacion
UNION ALL
SELECT 'fact_clima_mensual', COUNT(*) FROM dw.fact_clima_mensual
UNION ALL
SELECT 'fact_normal_climatologica', COUNT(*) FROM dw.fact_normal_climatologica;

-- 7. Comprobar lagunas reales: NULL no significa cero.
SELECT e.indicativo, e.nombre_estacion, a.anio, COUNT(*) AS meses,
       COUNT(*) FILTER (WHERE c.temperatura_media_c IS NULL) AS sin_temperatura,
       COUNT(*) FILTER (WHERE c.dias_lluvia IS NULL) AS sin_dias_lluvia
FROM dw.fact_clima_mensual AS c
JOIN dw.dim_estacion AS e USING (id_estacion)
JOIN dw.dim_anio AS a USING (id_anio)
GROUP BY e.indicativo, e.nombre_estacion, a.anio
ORDER BY e.indicativo, a.anio;
