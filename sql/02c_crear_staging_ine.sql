-- APD Alicante 2023-2024: preparación para importar el CSV del INE
-- Ejecutar en la base accidentes_alicante.
-- El CSV se importa mediante pgAdmin > Import/Export Data (Import).
-- Separador: ; | Header: Sí | Encoding: UTF8 | Quote: "
CREATE SCHEMA IF NOT EXISTS staging;

CREATE TABLE IF NOT EXISTS staging.ine_poblacion_raw (
    cod_municipio TEXT,
    municipio TEXT,
    anyo TEXT,
    poblacion_total TEXT,
    poblacion_hombres TEXT,
    poblacion_mujeres TEXT
);

-- Antes de reimportar un CSV, ejecutar SOLO esta línea de forma independiente:
-- TRUNCATE TABLE staging.ine_poblacion_raw;

SELECT COUNT(*) AS registros_antes_de_importar FROM staging.ine_poblacion_raw;
