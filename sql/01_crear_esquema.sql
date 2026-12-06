-- APD - Accidentes Alicante 2023-2024
-- Apartado 3.3 / 3.4: preparacion de esquemas PostgreSQL
-- PRECONDICION: conectarse antes a la base de datos accidentes_alicante.
-- Este archivo no crea la base de datos, solo sus esquemas internos.
-- Reejecutable sin borrar los datos existentes.

CREATE SCHEMA IF NOT EXISTS staging;
CREATE SCHEMA IF NOT EXISTS dw;

COMMENT ON SCHEMA staging IS 'Tablas de entrada temporal y datos antes de integrar mediante ETL.';
COMMENT ON SCHEMA dw IS 'Almacen dimensional de accidentalidad, poblacion y climatologia de Alicante.';
