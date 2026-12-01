-- ============================================================================
-- APD | Almacen de datos de accidentes con victimas (Alicante, 2023-2024)
-- 04_restricciones.sql | PostgreSQL 18
-- Ejecutar sobre la base accidentes_alicante, DESPUES de 03_hechos.sql.
--
-- Este script:
--   1) Declara las claves foraneas entre los hechos y las dimensiones.
--   2) Crea indices utiles para las consultas multidimensionales.
--   3) Muestra un resumen de las FK creadas.
--
-- REEJECUTABLE: comprueba la existencia de cada FK, usa CREATE INDEX IF NOT EXISTS.
-- NO borra tablas ni datos. NO modifica los datos originales.
-- ============================================================================

BEGIN;

-- 1. CLAVES FORANEAS ---------------------------------------------------------
-- Se utiliza un bloque DO para que la creacion sea idempotente:
-- PostgreSQL no admite ADD CONSTRAINT IF NOT EXISTS directamente.
DO $$
DECLARE
    enlace RECORD;
    nombre_fk TEXT;
BEGIN
    FOR enlace IN
        SELECT * FROM (VALUES
            -- fact_accidente: 1 fila por siniestro DGT
            ('fact_accidente', 'id_anio',          'dim_anio',          'id_anio'),
            ('fact_accidente', 'id_mes',           'dim_mes',           'id_mes'),
            ('fact_accidente', 'id_dia_semana',    'dim_dia_semana',    'id_dia_semana'),
            ('fact_accidente', 'id_hora',          'dim_hora',          'id_hora'),
            ('fact_accidente', 'id_municipio',     'dim_municipio',     'id_municipio'),
            ('fact_accidente', 'id_via',           'dim_via',           'id_via'),
            ('fact_accidente', 'id_ambiente',      'dim_ambiente',      'id_ambiente'),
            ('fact_accidente', 'id_tipo_accidente','dim_tipo_accidente','id_tipo_accidente'),

            -- fact_poblacion_municipal: municipio y anio
            ('fact_poblacion_municipal', 'id_municipio', 'dim_municipio', 'id_municipio'),
            ('fact_poblacion_municipal', 'id_anio',      'dim_anio',      'id_anio'),

            -- fact_clima_mensual: estacion, anio y mes
            ('fact_clima_mensual', 'id_estacion', 'dim_estacion', 'id_estacion'),
            ('fact_clima_mensual', 'id_anio',     'dim_anio',     'id_anio'),
            ('fact_clima_mensual', 'id_mes',      'dim_mes',      'id_mes'),

            -- fact_normal_climatologica: estacion y mes historico
            ('fact_normal_climatologica', 'id_estacion', 'dim_estacion', 'id_estacion'),
            ('fact_normal_climatologica', 'id_mes',      'dim_mes',      'id_mes')
        ) AS v(tabla_hechos, columna_hechos, tabla_dimension, columna_dimension)
    LOOP
        nombre_fk := 'fk_' || enlace.tabla_hechos || '_' ||
                     substring(enlace.columna_hechos FROM 4);

        IF NOT EXISTS (
            SELECT 1
            FROM pg_constraint AS c
            JOIN pg_class AS t ON t.oid = c.conrelid
            JOIN pg_namespace AS n ON n.oid = t.relnamespace
            WHERE n.nspname = 'dw'
              AND t.relname = enlace.tabla_hechos
              AND c.conname = nombre_fk
        ) THEN
            EXECUTE format(
                'ALTER TABLE dw.%I ADD CONSTRAINT %I '
                || 'FOREIGN KEY (%I) REFERENCES dw.%I (%I) '
                || 'ON UPDATE RESTRICT ON DELETE RESTRICT',
                enlace.tabla_hechos,
                nombre_fk,
                enlace.columna_hechos,
                enlace.tabla_dimension,
                enlace.columna_dimension
            );
        END IF;
    END LOOP;
END
$$ LANGUAGE plpgsql;

-- 2. INDICES PARA ANALISIS ---------------------------------------------------
-- Nota: PRIMARY KEY y UNIQUE ya generan indices automaticamente.
-- En particular, la unicidad (id_anio, id_accidente_dgt) ya esta indexada.

-- Analisis de accidentes por ano/mes, municipio, carretera, ambiente y hora.
CREATE INDEX IF NOT EXISTS idx_fact_accidente_anio_mes
    ON dw.fact_accidente (id_anio, id_mes);
CREATE INDEX IF NOT EXISTS idx_fact_accidente_municipio_anio
    ON dw.fact_accidente (id_municipio, id_anio);
CREATE INDEX IF NOT EXISTS idx_fact_accidente_via
    ON dw.fact_accidente (id_via);
CREATE INDEX IF NOT EXISTS idx_fact_accidente_ambiente
    ON dw.fact_accidente (id_ambiente);
CREATE INDEX IF NOT EXISTS idx_fact_accidente_tipo
    ON dw.fact_accidente (id_tipo_accidente);
CREATE INDEX IF NOT EXISTS idx_fact_accidente_dia_hora
    ON dw.fact_accidente (id_dia_semana, id_hora);

-- La clave UNIQUE (id_municipio, id_anio) ya indexa municipio + ano.
-- Este indice facilita consultas de poblacion por ano.
CREATE INDEX IF NOT EXISTS idx_fact_poblacion_anio
    ON dw.fact_poblacion_municipal (id_anio);

-- El UNIQUE (id_estacion, id_anio, id_mes) ya cubre consultas por estacion.
CREATE INDEX IF NOT EXISTS idx_fact_clima_anio_mes
    ON dw.fact_clima_mensual (id_anio, id_mes);

-- El UNIQUE (id_estacion, id_mes, periodo_referencia) cubre estacion.
CREATE INDEX IF NOT EXISTS idx_fact_normales_mes
    ON dw.fact_normal_climatologica (id_mes);

COMMIT;

-- 3. COMPROBACION -------------------------------------------------------------
-- Deben existir 15 FK del modelo, si no habia ya otras ajenas.
SELECT
    t.relname AS tabla_hechos,
    c.conname AS nombre_restriccion,
    pg_get_constraintdef(c.oid) AS definicion
FROM pg_constraint AS c
JOIN pg_class AS t ON t.oid = c.conrelid
JOIN pg_namespace AS n ON n.oid = t.relnamespace
WHERE n.nspname = 'dw'
  AND t.relname LIKE 'fact_%'
  AND c.contype = 'f'
ORDER BY t.relname, c.conname;
