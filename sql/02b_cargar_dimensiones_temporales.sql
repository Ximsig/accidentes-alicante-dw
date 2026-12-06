-- Proyecto: accidentes-alicante-dw
-- 02b_cargar_dimensiones_temporales.sql
-- Datos de referencia de tiempo para el modelo multidimensional
-- Requiere: 01_crear_esquema.sql y 02_dimensiones.sql
-- Reejecutable: ON CONFLICT evita duplicados.
-- IMPORTANTE: dia_semana utiliza codificacion INTERNA ISO 1=Lunes ... 7=Domingo.
-- Antes de cargar DGT, verificar los codigos de origen y mapearlos expresamente a esta codificacion.
-- Estacion del anio: criterio meteorologico (invierno dic-feb, primavera mar-may,
-- verano jun-ago, otonio sep-nov).

BEGIN;

INSERT INTO dw.dim_anio (anio)
VALUES (2023), (2024)
ON CONFLICT (anio) DO NOTHING;

INSERT INTO dw.dim_mes (numero_mes, nombre_mes, trimestre, estacion_anio)
VALUES
(1, 'enero', 1, 'invierno'),
(2, 'febrero', 1, 'invierno'),
(3, 'marzo', 1, 'primavera'),
(4, 'abril', 2, 'primavera'),
(5, 'mayo', 2, 'primavera'),
(6, 'junio', 2, 'verano'),
(7, 'julio', 3, 'verano'),
(8, 'agosto', 3, 'verano'),
(9, 'septiembre', 3, 'otono'),
(10, 'octubre', 4, 'otono'),
(11, 'noviembre', 4, 'otono'),
(12, 'diciembre', 4, 'invierno')
ON CONFLICT (numero_mes) DO NOTHING;

INSERT INTO dw.dim_dia_semana (numero_dia, nombre_dia, fin_semana)
VALUES
(1, 'lunes', FALSE),
(2, 'martes', FALSE),
(3, 'miercoles', FALSE),
(4, 'jueves', FALSE),
(5, 'viernes', FALSE),
(6, 'sabado', TRUE),
(7, 'domingo', TRUE)
ON CONFLICT (numero_dia) DO NOTHING;

INSERT INTO dw.dim_hora (hora, franja_horaria)
SELECT h::SMALLINT,
       CASE
         WHEN h BETWEEN 0 AND 5 THEN 'madrugada'
         WHEN h BETWEEN 6 AND 11 THEN 'manana'
         WHEN h BETWEEN 12 AND 17 THEN 'tarde'
         ELSE 'noche'
       END
FROM generate_series(0, 23) AS h
ON CONFLICT (hora) DO NOTHING;

COMMIT;

-- Resultados esperados en una instalacion inicialmente vacia:
-- dim_anio: 2, dim_mes: 12, dim_dia_semana: 7, dim_hora: 24.
SELECT 'dim_anio' AS tabla, COUNT(*) AS filas FROM dw.dim_anio
UNION ALL SELECT 'dim_mes', COUNT(*) FROM dw.dim_mes
UNION ALL SELECT 'dim_dia_semana', COUNT(*) FROM dw.dim_dia_semana
UNION ALL SELECT 'dim_hora', COUNT(*) FROM dw.dim_hora;
