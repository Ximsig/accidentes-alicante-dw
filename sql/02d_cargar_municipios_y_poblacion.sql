-- APD Alicante 2023-2024: validación del INE y carga de dimensión y hecho
-- Requisitos: 01_crear_esquema.sql, 02_dimensiones.sql, 03_hechos.sql,
-- 04_restricciones.sql, 02b_cargar_dimensiones_temporales.sql y
-- CSV INE importado a staging.ine_poblacion_raw (282 filas).
-- Reejecutable sin duplicar municipios ni hechos de población.

BEGIN;

DO $$
DECLARE
    n_filas INTEGER;
    n_municipios INTEGER;
BEGIN
    SELECT COUNT(*), COUNT(DISTINCT cod_municipio)
      INTO n_filas, n_municipios
      FROM staging.ine_poblacion_raw;

    IF n_filas <> 282 OR n_municipios <> 141 THEN
        RAISE EXCEPTION 'INE incompleto: % filas y % municipios, esperado 282 y 141',
            n_filas, n_municipios;
    END IF;

    IF EXISTS (
        SELECT 1 FROM staging.ine_poblacion_raw
        WHERE cod_municipio IS NULL OR cod_municipio !~ '^03[0-9]{3}$'
           OR municipio IS NULL OR btrim(municipio) = ''
           OR anyo NOT IN ('2023', '2024')
           OR poblacion_total IS NULL OR poblacion_total !~ '^[0-9]+$'
           OR poblacion_hombres IS NULL OR poblacion_hombres !~ '^[0-9]+$'
           OR poblacion_mujeres IS NULL OR poblacion_mujeres !~ '^[0-9]+$'
    ) THEN
        RAISE EXCEPTION 'INE: valores nulos, codigos o cifras no validos';
    END IF;

    IF EXISTS (
        SELECT 1 FROM staging.ine_poblacion_raw
        GROUP BY cod_municipio, anyo HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'INE: hay duplicados de municipio y anio';
    END IF;

    IF EXISTS (
        SELECT 1 FROM staging.ine_poblacion_raw
        WHERE poblacion_total::INTEGER < 0
           OR poblacion_total::INTEGER <> poblacion_hombres::INTEGER + poblacion_mujeres::INTEGER
    ) THEN
        RAISE EXCEPTION 'INE: poblacion total no coincide con hombres + mujeres';
    END IF;

    IF (SELECT COUNT(*) FROM dw.dim_anio WHERE anio IN (2023, 2024)) <> 2 THEN
        RAISE EXCEPTION 'Faltan 2023 y 2024 en dw.dim_anio';
    END IF;
END $$;

-- Clave 00000: agrupacion DGT, NO corresponde a un municipio del INE.
INSERT INTO dw.dim_municipio (
    codigo_ine, codigo_municipio_dgt, nombre_municipio,
    provincia, comunidad_autonoma, es_municipio_agrupado
)
VALUES (
    NULL, '00000', 'Municipio no identificado (agrupación DGT)',
    'Alicante', 'Comunitat Valenciana', TRUE
)
ON CONFLICT (codigo_municipio_dgt) DO NOTHING;

-- 141 municipios reales, usando codigos oficiales de cinco caracteres.
INSERT INTO dw.dim_municipio (
    codigo_ine, codigo_municipio_dgt, nombre_municipio,
    provincia, comunidad_autonoma, es_municipio_agrupado
)
SELECT DISTINCT ON (cod_municipio)
    cod_municipio::CHAR(5), cod_municipio::CHAR(5), municipio,
    'Alicante', 'Comunitat Valenciana', FALSE
FROM staging.ine_poblacion_raw
ORDER BY cod_municipio, anyo DESC
ON CONFLICT (codigo_municipio_dgt) DO UPDATE
SET nombre_municipio = EXCLUDED.nombre_municipio,
    codigo_ine = EXCLUDED.codigo_ine;

-- Poblacion: grano municipio y año. NO incluye el codigo DGT 00000.
INSERT INTO dw.fact_poblacion_municipal (
    id_municipio, id_anio, poblacion_total, poblacion_hombres, poblacion_mujeres
)
SELECT m.id_municipio,
       a.id_anio,
       r.poblacion_total::INTEGER,
       r.poblacion_hombres::INTEGER,
       r.poblacion_mujeres::INTEGER
FROM staging.ine_poblacion_raw AS r
JOIN dw.dim_municipio AS m
  ON m.codigo_municipio_dgt = r.cod_municipio::CHAR(5)
JOIN dw.dim_anio AS a
  ON a.anio = r.anyo::SMALLINT
ON CONFLICT (id_municipio, id_anio) DO UPDATE
SET poblacion_total = EXCLUDED.poblacion_total,
    poblacion_hombres = EXCLUDED.poblacion_hombres,
    poblacion_mujeres = EXCLUDED.poblacion_mujeres;

COMMIT;

-- Verificacion: 282 en staging, 142 en municipio (141 + agrupado) y 282 en poblacion.
SELECT 'staging_ine' AS tabla, COUNT(*) AS filas FROM staging.ine_poblacion_raw
UNION ALL
SELECT 'dim_municipio', COUNT(*) FROM dw.dim_municipio
UNION ALL
SELECT 'fact_poblacion_municipal', COUNT(*) FROM dw.fact_poblacion_municipal;

-- Validacion complementaria por año:
SELECT a.anio, COUNT(*) AS municipios,
       SUM(p.poblacion_total) AS poblacion_total
FROM dw.fact_poblacion_municipal AS p
JOIN dw.dim_anio AS a ON p.id_anio = a.id_anio
GROUP BY a.anio
ORDER BY a.anio;
