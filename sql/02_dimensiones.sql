-- =============================================================
-- Proyecto APD | Alicante 2023-2024 | 02_dimensiones.sql
-- PostgreSQL 18 | Ejecutar después de 01_crear_esquema.sql
-- Solo estructuras: la carga de datos corresponde al ETL.
-- Idempotente: CREATE TABLE IF NOT EXISTS.
-- =============================================================

-- AÑO
CREATE TABLE IF NOT EXISTS dw.dim_anio (
    id_anio SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    anio SMALLINT NOT NULL UNIQUE,
    CONSTRAINT chk_anio CHECK (anio BETWEEN 2000 AND 2100)
);

-- MES
CREATE TABLE IF NOT EXISTS dw.dim_mes (
    id_mes SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    numero_mes SMALLINT NOT NULL UNIQUE,
    nombre_mes VARCHAR(15) NOT NULL,
    trimestre SMALLINT NOT NULL,
    estacion_anio VARCHAR(15),
    CONSTRAINT chk_mes CHECK (numero_mes BETWEEN 1 AND 12),
    CONSTRAINT chk_trimestre CHECK (trimestre BETWEEN 1 AND 4)
);

-- DÍA DE LA SEMANA
CREATE TABLE IF NOT EXISTS dw.dim_dia_semana (
    id_dia_semana SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    numero_dia SMALLINT NOT NULL UNIQUE,
    nombre_dia VARCHAR(15) NOT NULL,
    fin_semana BOOLEAN NOT NULL,
    CONSTRAINT chk_dia CHECK (numero_dia BETWEEN 1 AND 7)
);

-- HORA
CREATE TABLE IF NOT EXISTS dw.dim_hora (
    id_hora SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    hora SMALLINT NOT NULL UNIQUE,
    franja_horaria VARCHAR(15) NOT NULL,
    CONSTRAINT chk_hora CHECK (hora BETWEEN 0 AND 23)
);

-- MUNICIPIO (INE). Caso DGT 00000 = agrupación no identificable.
CREATE TABLE IF NOT EXISTS dw.dim_municipio (
    id_municipio INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo_ine CHAR(5) UNIQUE,
    codigo_municipio_dgt CHAR(5) NOT NULL UNIQUE,
    nombre_municipio VARCHAR(130) NOT NULL,
    provincia VARCHAR(80) NOT NULL DEFAULT 'Alicante',
    comunidad_autonoma VARCHAR(80) NOT NULL DEFAULT 'Comunitat Valenciana',
    es_municipio_agrupado BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT chk_municipio_agrupado CHECK (
        (es_municipio_agrupado AND codigo_municipio_dgt = '00000' AND codigo_ine IS NULL)
        OR (NOT es_municipio_agrupado AND codigo_ine IS NOT NULL)
    )
);

-- VÍA (códigos originales DGT; km se conservará en fact_accidente).
CREATE TABLE IF NOT EXISTS dw.dim_via (
    id_via INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    zona SMALLINT,
    zona_agrupada SMALLINT,
    carretera VARCHAR(120),
    titularidad_via SMALLINT,
    tipo_via SMALLINT,
    sentido_1f SMALLINT,
    trazado_planta SMALLINT,
    nudo SMALLINT,
    CONSTRAINT uq_dim_via UNIQUE NULLS NOT DISTINCT (
        zona, zona_agrupada, carretera, titularidad_via,
        tipo_via, sentido_1f, trazado_planta, nudo
    )
);

-- AMBIENTE DEL ACCIDENTE (DGT, no se confunde con AEMET mensual).
CREATE TABLE IF NOT EXISTS dw.dim_ambiente (
    id_ambiente INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    condicion_meteo SMALLINT,
    condicion_niebla SMALLINT,
    condicion_viento SMALLINT,
    condicion_firme SMALLINT,
    condicion_iluminacion SMALLINT,
    visib_restringida_por INTEGER,
    condicion_nivel_circula SMALLINT,
    CONSTRAINT uq_dim_ambiente UNIQUE NULLS NOT DISTINCT (
        condicion_meteo, condicion_niebla, condicion_viento,
        condicion_firme, condicion_iluminacion,
        visib_restringida_por, condicion_nivel_circula
    )
);

-- TIPO DE ACCIDENTE. Código 'SIN_DATO' para registros en blanco.
CREATE TABLE IF NOT EXISTS dw.dim_tipo_accidente (
    id_tipo_accidente INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    codigo_tipo_accidente VARCHAR(10) NOT NULL UNIQUE,
    nombre_tipo_accidente VARCHAR(140) NOT NULL
);

-- ESTACIÓN AEMET. Coordenadas opcionales hasta validar el maestro.
CREATE TABLE IF NOT EXISTS dw.dim_estacion (
    id_estacion INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    indicativo VARCHAR(10) NOT NULL UNIQUE,
    nombre_estacion VARCHAR(120) NOT NULL,
    latitud NUMERIC(9,6),
    longitud NUMERIC(9,6),
    CONSTRAINT chk_latitud_estacion CHECK (latitud BETWEEN -90 AND 90),
    CONSTRAINT chk_longitud_estacion CHECK (longitud BETWEEN -180 AND 180)
);

-- Verificación: deben verse 9 dimensiones.
SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'dw' AND table_name LIKE 'dim_%'
ORDER BY table_name;
