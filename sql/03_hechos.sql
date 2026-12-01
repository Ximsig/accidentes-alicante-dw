-- ============================================================================
-- APD | Data Warehouse de accidentes de Alicante (2023-2024)
-- 03_hechos.sql | PostgreSQL 18
-- Ejecutar sobre la base accidentes_alicante, DESPUES de 02_dimensiones.sql.
--
-- Las claves foraneas y los indices complementarios se añadiran en
-- 04_restricciones.sql, segun la estructura acordada del repositorio.
-- Este script solo crea tablas vacias. La carga se realizara mediante ETL.
-- ============================================================================

BEGIN;

-- 1. DGT: una fila por accidente con victimas.
CREATE TABLE IF NOT EXISTS dw.fact_accidente (
    id_fact_accidente BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,

    -- Clave natural de la DGT: (año, identificador del accidente).
    id_accidente_dgt INTEGER NOT NULL,

    -- Referencias a las dimensiones (las FOREIGN KEY se crean en el script 04).
    id_anio SMALLINT NOT NULL,
    id_mes SMALLINT NOT NULL,
    id_dia_semana SMALLINT NOT NULL,
    id_hora SMALLINT NOT NULL,
    id_municipio INTEGER NOT NULL,
    id_via INTEGER NOT NULL,
    id_ambiente INTEGER NOT NULL,
    id_tipo_accidente INTEGER NOT NULL,

    -- Detalle no agregable: punto kilometrico, cuando la DGT lo ofrece.
    km NUMERIC(10,3),

    -- Medidas aditivas: 1 fila representa exactamente 1 accidente.
    numero_accidentes SMALLINT NOT NULL DEFAULT 1,
    total_mu24h INTEGER NOT NULL,
    total_hg24h INTEGER NOT NULL,
    total_hl24h INTEGER NOT NULL,
    total_victimas_24h INTEGER NOT NULL,
    total_mu30df INTEGER NOT NULL,
    total_hg30df INTEGER NOT NULL,
    total_hl30df INTEGER NOT NULL,
    total_victimas_30df INTEGER NOT NULL,
    total_vehiculos INTEGER NOT NULL,

    -- Indicadores derivados automaticamente: NO insertarlos desde Pentaho.
    es_accidente_mortal_24h BOOLEAN
        GENERATED ALWAYS AS (total_mu24h > 0) STORED,
    es_accidente_mortal_30df BOOLEAN
        GENERATED ALWAYS AS (total_mu30df > 0) STORED,
    gravedad_24h VARCHAR(10)
        GENERATED ALWAYS AS (
            CASE WHEN total_mu24h > 0 THEN 'mortal'
                 WHEN total_hg24h > 0 THEN 'grave'
                 ELSE 'leve' END
        ) STORED,
    gravedad_30df VARCHAR(10)
        GENERATED ALWAYS AS (
            CASE WHEN total_mu30df > 0 THEN 'mortal'
                 WHEN total_hg30df > 0 THEN 'grave'
                 ELSE 'leve' END
        ) STORED,

    fecha_carga TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_fact_accidente_negocio UNIQUE (id_anio, id_accidente_dgt),
    CONSTRAINT ck_fact_accidente_unitario CHECK (numero_accidentes = 1),
    CONSTRAINT ck_fact_accidente_km CHECK (km IS NULL OR km >= 0),
    CONSTRAINT ck_fact_accidente_victimas24 CHECK (
        total_mu24h >= 0 AND total_hg24h >= 0 AND total_hl24h >= 0
        AND total_victimas_24h >= 1
    ),
    CONSTRAINT ck_fact_accidente_victimas30 CHECK (
        total_mu30df >= 0 AND total_hg30df >= 0 AND total_hl30df >= 0
        AND total_victimas_30df >= 1
    ),
    CONSTRAINT ck_fact_accidente_vehiculos CHECK (total_vehiculos >= 0)
);

-- ATENCION: no imponer total_victimas_24h = mu24h+hg24h+hl24h.
-- El fichero DGT actual presenta una discrepancia real que debe auditarse
-- en staging/ETL, no corregirse ni descartarse sin justificacion.

-- 2. INE: una fila por municipio identificado y año.
CREATE TABLE IF NOT EXISTS dw.fact_poblacion_municipal (
    id_fact_poblacion BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_municipio INTEGER NOT NULL,
    id_anio SMALLINT NOT NULL,
    poblacion_total INTEGER NOT NULL,
    poblacion_hombres INTEGER NOT NULL,
    poblacion_mujeres INTEGER NOT NULL,
    fecha_carga TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_fact_poblacion_municipio_anio UNIQUE (id_municipio, id_anio),
    CONSTRAINT ck_fact_poblacion_no_negativa CHECK (
        poblacion_total >= 0 AND poblacion_hombres >= 0 AND poblacion_mujeres >= 0
    ),
    CONSTRAINT ck_fact_poblacion_suma CHECK (
        poblacion_total = poblacion_hombres + poblacion_mujeres
    )
);

-- 3. AEMET: una fila por estacion meteorologica, año y mes.
CREATE TABLE IF NOT EXISTS dw.fact_clima_mensual (
    id_fact_clima BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_estacion INTEGER NOT NULL,
    id_anio SMALLINT NOT NULL,
    id_mes SMALLINT NOT NULL,

    precipitacion_mensual_mm NUMERIC(9,2),
    temperatura_media_c NUMERIC(6,2),
    media_maximas_c NUMERIC(6,2),
    media_minimas_c NUMERIC(6,2),
    dias_lluvia SMALLINT,
    dias_niebla SMALLINT,
    dias_tormenta SMALLINT,
    humedad_relativa_pct NUMERIC(5,2),

    -- Campos sin reinterpretar hasta contrastar unidades y formatos originales.
    viento_medio_valor_original VARCHAR(80),
    precipitacion_diaria_maxima_original VARCHAR(80),
    fuente VARCHAR(200),
    fecha_carga TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_fact_clima_estacion_anio_mes UNIQUE (id_estacion, id_anio, id_mes),
    CONSTRAINT ck_fact_clima_precipitacion CHECK (
        precipitacion_mensual_mm IS NULL OR precipitacion_mensual_mm >= 0
    ),
    CONSTRAINT ck_fact_clima_dias_lluvia CHECK (
        dias_lluvia IS NULL OR dias_lluvia BETWEEN 0 AND 31
    ),
    CONSTRAINT ck_fact_clima_dias_niebla CHECK (
        dias_niebla IS NULL OR dias_niebla BETWEEN 0 AND 31
    ),
    CONSTRAINT ck_fact_clima_dias_tormenta CHECK (
        dias_tormenta IS NULL OR dias_tormenta BETWEEN 0 AND 31
    ),
    CONSTRAINT ck_fact_clima_humedad CHECK (
        humedad_relativa_pct IS NULL OR humedad_relativa_pct BETWEEN 0 AND 100
    )
);

-- 4. AEMET: normales mensuales de referencia, periodo 1991-2020.
CREATE TABLE IF NOT EXISTS dw.fact_normal_climatologica (
    id_fact_normal BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    id_estacion INTEGER NOT NULL,
    id_mes SMALLINT NOT NULL,
    periodo_referencia VARCHAR(12) NOT NULL DEFAULT '1991-2020',

    precipitacion_media_historica_mm NUMERIC(9,2),
    temperatura_media_historica_c NUMERIC(6,2),
    dias_lluvia_media_historica NUMERIC(6,2),
    fuente VARCHAR(200),
    fecha_carga TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT uq_fact_normal_estacion_mes_periodo
        UNIQUE (id_estacion, id_mes, periodo_referencia),
    CONSTRAINT ck_fact_normal_precipitacion CHECK (
        precipitacion_media_historica_mm IS NULL
        OR precipitacion_media_historica_mm >= 0
    ),
    CONSTRAINT ck_fact_normal_dias_lluvia CHECK (
        dias_lluvia_media_historica IS NULL
        OR dias_lluvia_media_historica BETWEEN 0 AND 31
    )
);

COMMIT;

-- Verificacion de estructura: deben aparecer cuatro hechos.
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'dw' AND table_name LIKE 'fact_%'
ORDER BY table_name;
