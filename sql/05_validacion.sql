-- =============================================================
-- PROYECTO: Accidentes con victimas en Alicante (2023-2024)
-- 05_validacion.sql - Control de estructura y carga del DW
-- PostgreSQL 18
-- Ejecutar conectado a la base de datos accidentes_alicante.
-- Este script NO modifica ni elimina datos.
-- =============================================================

-- 1. Resumen de tablas dimensionales y de hechos.
SELECT
    count(*) FILTER (WHERE table_name LIKE 'dim_%') AS dimensiones,
    count(*) FILTER (WHERE table_name LIKE 'fact_%') AS tablas_hechos,
    count(*) AS tablas_totales
FROM information_schema.tables
WHERE table_schema = 'dw' AND table_type = 'BASE TABLE';
-- Esperado en el modelo: 9, 4, 13.

-- 2. Verificar individualmente las trece tablas previstas.
WITH esperadas(tabla) AS (
    VALUES ('dim_anio'),('dim_mes'),('dim_dia_semana'),('dim_hora'),
           ('dim_municipio'),('dim_via'),('dim_ambiente'),
           ('dim_tipo_accidente'),('dim_estacion'),
           ('fact_accidente'),('fact_poblacion_municipal'),
           ('fact_clima_mensual'),('fact_normal_climatologica')
)
SELECT e.tabla,
       CASE WHEN t.table_name IS NOT NULL THEN 'OK' ELSE 'FALTA' END AS estado
FROM esperadas AS e
LEFT JOIN information_schema.tables AS t
  ON t.table_schema = 'dw'
 AND t.table_type = 'BASE TABLE'
 AND t.table_name = e.tabla
ORDER BY e.tabla;

-- 3. Recuento de claves primarias y foraneas.
SELECT
    constraint_type,
    count(*) AS cantidad
FROM information_schema.table_constraints
WHERE constraint_schema = 'dw'
  AND constraint_type IN ('PRIMARY KEY', 'FOREIGN KEY', 'UNIQUE')
GROUP BY constraint_type
ORDER BY constraint_type;
-- Esperado: al menos 13 PK (una por tabla), 15 FK.

-- 4. Detalle de las claves foraneas.
SELECT tc.table_name AS tabla_hechos,
       tc.constraint_name AS restriccion
FROM information_schema.table_constraints tc
WHERE tc.constraint_schema = 'dw'
  AND tc.constraint_type = 'FOREIGN KEY'
ORDER BY tc.table_name, tc.constraint_name;

-- 5. Numero exacto de registros en cada tabla de hechos.
-- Antes de la carga normalmente devolveran 0.
SELECT 'fact_accidente' AS tabla, COUNT(*) AS filas FROM dw.fact_accidente
UNION ALL
SELECT 'fact_poblacion_municipal', COUNT(*) FROM dw.fact_poblacion_municipal
UNION ALL
SELECT 'fact_clima_mensual', COUNT(*) FROM dw.fact_clima_mensual
UNION ALL
SELECT 'fact_normal_climatologica', COUNT(*) FROM dw.fact_normal_climatologica;
-- Tras la carga, si no se descartan registros ni cambian las fuentes:
-- accidentes 7645, poblacion 282, clima 48, normales 24.
-- Si hay diferencias, investigar; no forzar esos totales artificialmente.

-- 6. Numero exacto de registros en las dimensiones.
SELECT 'dim_anio' AS tabla, COUNT(*) AS filas FROM dw.dim_anio
UNION ALL SELECT 'dim_mes', COUNT(*) FROM dw.dim_mes
UNION ALL SELECT 'dim_dia_semana', COUNT(*) FROM dw.dim_dia_semana
UNION ALL SELECT 'dim_hora', COUNT(*) FROM dw.dim_hora
UNION ALL SELECT 'dim_municipio', COUNT(*) FROM dw.dim_municipio
UNION ALL SELECT 'dim_via', COUNT(*) FROM dw.dim_via
UNION ALL SELECT 'dim_ambiente', COUNT(*) FROM dw.dim_ambiente
UNION ALL SELECT 'dim_tipo_accidente', COUNT(*) FROM dw.dim_tipo_accidente
UNION ALL SELECT 'dim_estacion', COUNT(*) FROM dw.dim_estacion;

-- Nota: la comprobacion de duplicados en claves naturales, la cobertura
-- territorial y las medidas de victimas se haran despues del ETL,
-- respetando los nombres definitivos de columnas y los codigos originales.
