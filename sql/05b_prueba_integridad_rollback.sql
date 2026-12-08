-- ========================================================================
-- APD Alicante 2023-2024 | Prueba reversible del DW | PostgreSQL 18
-- Archivo adicional: sql/05b_prueba_integridad_rollback.sql
-- Requiere ejecutar antes 01, 02, 03 y 04.
-- Ejecucion: abrir en Query Tool de la BD accidentes_alicante y pulsar F5.
-- No usar «ejecutar solo seleccion»; ejecutar el archivo ENTERO.
--
-- INSERCIONES SINTETICAS, NO SON ACCIDENTES/POBLACION/METEO REALES.
-- La transaccion finaliza con ROLLBACK: no persisten filas de prueba.
-- Las secuencias IDENTITY pueden avanzar pese al ROLLBACK (normal).
-- ========================================================================

BEGIN;

DO $prueba$
DECLARE
    v_anio SMALLINT;
    v_mes SMALLINT;
    v_dia SMALLINT;
    v_hora SMALLINT;
    v_municipio INTEGER;
    v_via INTEGER;
    v_ambiente INTEGER;
    v_tipo INTEGER;
    v_estacion INTEGER;
    v_accidente BIGINT;
    v_poblacion BIGINT;
    v_clima BIGINT;
    v_normal BIGINT;
    v_gravedad VARCHAR(10);
    v_mortal BOOLEAN;
    v_total INTEGER;
BEGIN
    -- 1. Dimensiones temporales: insertar valores si aun no existen.
    INSERT INTO dw.dim_anio (anio) VALUES (2099)
    ON CONFLICT (anio) DO NOTHING;
    SELECT id_anio INTO STRICT v_anio FROM dw.dim_anio WHERE anio = 2099;

    INSERT INTO dw.dim_mes (numero_mes, nombre_mes, trimestre, estacion_anio)
    VALUES (12, 'diciembre', 4, 'invierno')
    ON CONFLICT (numero_mes) DO NOTHING;
    SELECT id_mes INTO STRICT v_mes FROM dw.dim_mes WHERE numero_mes = 12;

    INSERT INTO dw.dim_dia_semana (numero_dia, nombre_dia, fin_semana)
    VALUES (7, 'domingo', TRUE)
    ON CONFLICT (numero_dia) DO NOTHING;
    SELECT id_dia_semana INTO STRICT v_dia FROM dw.dim_dia_semana WHERE numero_dia = 7;

    INSERT INTO dw.dim_hora (hora, franja_horaria)
    VALUES (23, 'noche')
    ON CONFLICT (hora) DO NOTHING;
    SELECT id_hora INTO STRICT v_hora FROM dw.dim_hora WHERE hora = 23;

    -- 2. Dimensiones adicionales de prueba (codigos artificiales).
    INSERT INTO dw.dim_municipio (
        codigo_ine, codigo_municipio_dgt, nombre_municipio,
        provincia, comunidad_autonoma, es_municipio_agrupado
    ) VALUES (
        '99998', '99998', 'MUNICIPIO PRUEBA - NO REAL',
        'Alicante', 'Comunitat Valenciana', FALSE
    ) RETURNING id_municipio INTO v_municipio;

    INSERT INTO dw.dim_via (zona, zona_agrupada, carretera)
    VALUES (9, 9, 'VIA-PRUEBA-ROLLBACK')
    RETURNING id_via INTO v_via;

    INSERT INTO dw.dim_ambiente (condicion_meteo, condicion_niebla)
    VALUES (-99, -99)
    RETURNING id_ambiente INTO v_ambiente;

    INSERT INTO dw.dim_tipo_accidente (codigo_tipo_accidente, nombre_tipo_accidente)
    VALUES ('TEST_P2', 'TIPO DE PRUEBA - NO REAL')
    RETURNING id_tipo_accidente INTO v_tipo;

    INSERT INTO dw.dim_estacion (indicativo, nombre_estacion)
    VALUES ('TEST_P2', 'ESTACION DE PRUEBA - NO REAL')
    RETURNING id_estacion INTO v_estacion;

    -- 3. Una fila sintetica en cada tabla de hechos.
    INSERT INTO dw.fact_accidente (
        id_accidente_dgt, id_anio, id_mes, id_dia_semana, id_hora,
        id_municipio, id_via, id_ambiente, id_tipo_accidente,
        km, total_mu24h, total_hg24h, total_hl24h, total_victimas_24h,
        total_mu30df, total_hg30df, total_hl30df, total_victimas_30df,
        total_vehiculos
    ) VALUES (
        -2147483599, v_anio, v_mes, v_dia, v_hora,
        v_municipio, v_via, v_ambiente, v_tipo,
        12.345, 0, 1, 1, 2,
        0, 1, 1, 2,
        1
    ) RETURNING id_fact_accidente INTO v_accidente;

    INSERT INTO dw.fact_poblacion_municipal (
        id_municipio, id_anio, poblacion_total, poblacion_hombres, poblacion_mujeres
    ) VALUES (v_municipio, v_anio, 100, 49, 51)
    RETURNING id_fact_poblacion INTO v_poblacion;

    INSERT INTO dw.fact_clima_mensual (
        id_estacion, id_anio, id_mes,
        precipitacion_mensual_mm, temperatura_media_c,
        dias_lluvia, fuente
    ) VALUES (v_estacion, v_anio, v_mes, 12.50, 15.00, 2, 'PRUEBA SINTETICA')
    RETURNING id_fact_clima INTO v_clima;

    INSERT INTO dw.fact_normal_climatologica (
        id_estacion, id_mes, periodo_referencia,
        precipitacion_media_historica_mm, temperatura_media_historica_c,
        dias_lluvia_media_historica, fuente
    ) VALUES (v_estacion, v_mes, '1991-2020', 10.00, 14.00, 3.00, 'PRUEBA SINTETICA')
    RETURNING id_fact_normal INTO v_normal;

    -- 4. Confirmar medidas y columnas calculadas.
    SELECT gravedad_24h, es_accidente_mortal_24h
      INTO STRICT v_gravedad, v_mortal
    FROM dw.fact_accidente WHERE id_fact_accidente = v_accidente;
    IF v_gravedad <> 'grave' OR v_mortal IS DISTINCT FROM FALSE THEN
        RAISE EXCEPTION 'FALLO: gravedad/indicador mortal calculados incorrectamente';
    END IF;
    RAISE NOTICE 'OK 1/7: accidente valido insertado y gravedad calculada = grave';

    SELECT COUNT(*) INTO v_total
    FROM dw.fact_accidente a
    JOIN dw.dim_municipio m ON m.id_municipio = a.id_municipio
    WHERE a.id_fact_accidente = v_accidente AND m.codigo_ine = '99998';
    IF v_total <> 1 THEN
        RAISE EXCEPTION 'FALLO: relacion accidente-municipio incorrecta';
    END IF;
    RAISE NOTICE 'OK 2/7: union entre accidente y municipio';

    IF NOT EXISTS (SELECT 1 FROM dw.fact_poblacion_municipal WHERE id_fact_poblacion = v_poblacion)
       OR NOT EXISTS (SELECT 1 FROM dw.fact_clima_mensual WHERE id_fact_clima = v_clima)
       OR NOT EXISTS (SELECT 1 FROM dw.fact_normal_climatologica WHERE id_fact_normal = v_normal) THEN
       RAISE EXCEPTION 'FALLO: no se insertaron los cuatro hechos';
    END IF;
    RAISE NOTICE 'OK 3/7: poblacion, clima mensual y normales insertados';

    -- 5. Casos invalidos: cada bloque EXCEPTION revierte solo el intento.
    BEGIN
        INSERT INTO dw.fact_poblacion_municipal (
            id_municipio, id_anio, poblacion_total, poblacion_hombres, poblacion_mujeres
        ) VALUES (-2147483599, v_anio, 10, 5, 5);
        RAISE EXCEPTION 'FALLO: se permitio una clave foranea inexistente';
    EXCEPTION WHEN foreign_key_violation THEN
        RAISE NOTICE 'OK 4/7: FK impide un municipio inexistente';
    END;

    BEGIN
        UPDATE dw.fact_poblacion_municipal
           SET poblacion_hombres = 99
         WHERE id_fact_poblacion = v_poblacion;
        RAISE EXCEPTION 'FALLO: se permitio poblacion total incoherente';
    EXCEPTION WHEN check_violation THEN
        RAISE NOTICE 'OK 5/7: CHECK impide poblacion distinta de hombres + mujeres';
    END;

    BEGIN
        INSERT INTO dw.fact_accidente (
            id_accidente_dgt, id_anio, id_mes, id_dia_semana, id_hora,
            id_municipio, id_via, id_ambiente, id_tipo_accidente,
            total_mu24h, total_hg24h, total_hl24h, total_victimas_24h,
            total_mu30df, total_hg30df, total_hl30df, total_victimas_30df,
            total_vehiculos
        ) VALUES (
            -2147483599, v_anio, v_mes, v_dia, v_hora,
            v_municipio, v_via, v_ambiente, v_tipo,
            0, 1, 1, 2, 0, 1, 1, 2, 1
        );
        RAISE EXCEPTION 'FALLO: se permitio duplicar (anio, id_accidente_dgt)';
    EXCEPTION WHEN unique_violation THEN
        RAISE NOTICE 'OK 6/7: UNIQUE impide accidente duplicado';
    END;

    RAISE NOTICE 'OK 7/7: todas las pruebas realizadas; ahora se revertiran';
END
$prueba$ LANGUAGE plpgsql;

-- Comprobar que existen temporalmente los cuatro hechos de prueba.
SELECT 'fact_accidente' AS tabla, COUNT(*) AS filas_prueba
FROM dw.fact_accidente WHERE id_accidente_dgt = -2147483599
UNION ALL
SELECT 'fact_poblacion_municipal', COUNT(*)
FROM dw.fact_poblacion_municipal WHERE poblacion_total = 100
  AND id_anio IN (SELECT id_anio FROM dw.dim_anio WHERE anio = 2099)
  AND id_municipio IN (SELECT id_municipio FROM dw.dim_municipio WHERE codigo_ine = '99998')
UNION ALL
SELECT 'fact_clima_mensual', COUNT(*)
FROM dw.fact_clima_mensual
WHERE fuente = 'PRUEBA SINTETICA'
  AND id_estacion IN (SELECT id_estacion FROM dw.dim_estacion WHERE indicativo = 'TEST_P2')
UNION ALL
SELECT 'fact_normal_climatologica', COUNT(*)
FROM dw.fact_normal_climatologica
WHERE fuente = 'PRUEBA SINTETICA'
  AND id_estacion IN (SELECT id_estacion FROM dw.dim_estacion WHERE indicativo = 'TEST_P2');
-- Se esperan cuatro filas, cada una con filas_prueba = 1.

ROLLBACK;

-- Resultado final esperado: cero filas de prueba persistentes.
SELECT 'accidente_sintetico' AS prueba, COUNT(*) AS filas_restantes
FROM dw.fact_accidente WHERE id_accidente_dgt = -2147483599
UNION ALL
SELECT 'municipio_sintetico', COUNT(*)
FROM dw.dim_municipio WHERE codigo_ine = '99998'
UNION ALL
SELECT 'estacion_sintetica', COUNT(*)
FROM dw.dim_estacion WHERE indicativo = 'TEST_P2';
-- Se esperan tres filas, todas con filas_restantes = 0.
