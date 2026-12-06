-- 02h_cargar_dgt.sql
-- Carga de dimension via, ambiente, tipo de accidente y fact_accidente.
-- Requisitos: scripts 01, 02, 02b, 02d (INE), 03, 04 y 02g;
-- staging.dgt_accidentes_raw debe contener exactamente 7645 filas.
-- SQL complementario para validar el modelo antes de la ETL definitiva Pentaho.
-- Reejecutable: dimensiones con ON CONFLICT, hechos con UPSERT.
-- Importante: el diccionario DGT confirma DIA_SEMANA 1=lunes ... 7=domingo.

BEGIN;

-- Verificacion previa: no se transforma ni se inserta si faltan datos.
DO $$
DECLARE
    n INTEGER;
BEGIN
    SELECT COUNT(*) INTO n FROM staging.dgt_accidentes_raw;
    IF n <> 7645 THEN
        RAISE EXCEPTION 'DGT: se esperaban 7645 filas en staging y se encontraron %',n;
    END IF;

    -- El SELECT sobre la vista tambien comprueba las conversiones numericas.
    IF EXISTS (
        SELECT 1 FROM staging.v_dgt_accidentes_normalizados AS s
        WHERE s.anio NOT IN (2023, 2024) OR s.anio IS NULL
           OR s.provincia <> 3 OR s.provincia IS NULL
           OR s.mes NOT BETWEEN 1 AND 12 OR s.mes IS NULL
           OR s.dia_semana NOT BETWEEN 1 AND 7 OR s.dia_semana IS NULL
           OR s.hora NOT BETWEEN 0 AND 23 OR s.hora IS NULL
           OR s.codigo_municipio IS NULL OR s.codigo_municipio !~ '^[0-9]{5}$'
           OR s.id_accidente_dgt IS NULL
           OR s.total_mu24h IS NULL OR s.total_hg24h IS NULL OR s.total_hl24h IS NULL
           OR s.total_mu30df IS NULL OR s.total_hg30df IS NULL OR s.total_hl30df IS NULL
           OR s.total_victimas_24h IS NULL OR s.total_victimas_30df IS NULL
           OR s.total_victimas_24h < 1 OR s.total_victimas_30df < 1
           OR s.total_mu24h < 0 OR s.total_hg24h < 0 OR s.total_hl24h < 0
           OR s.total_mu30df < 0 OR s.total_hg30df < 0 OR s.total_hl30df < 0
           OR s.total_vehiculos IS NULL OR s.total_vehiculos < 0
           OR (s.km IS NOT NULL AND s.km < 0)
    ) THEN
        RAISE EXCEPTION 'DGT: datos basicos fuera de rango o claves no validas';
    END IF;

    IF EXISTS (
        SELECT 1 FROM staging.v_dgt_accidentes_normalizados
        GROUP BY anio, id_accidente_dgt HAVING COUNT(*) > 1
    ) THEN
        RAISE EXCEPTION 'DGT: accidente repetido para la misma combinacion anio+ID';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM staging.v_dgt_accidentes_normalizados AS s
        LEFT JOIN dw.dim_municipio AS m
          ON m.codigo_municipio_dgt = s.codigo_municipio
        WHERE m.id_municipio IS NULL
    ) THEN
        RAISE EXCEPTION 'DGT: hay municipios no vinculables a INE/agrupado 00000';
    END IF;

    IF (SELECT COUNT(*) FROM dw.dim_anio WHERE anio IN (2023,2024)) <> 2
       OR (SELECT COUNT(*) FROM dw.dim_mes) <> 12
       OR (SELECT COUNT(*) FROM dw.dim_dia_semana) <> 7
       OR (SELECT COUNT(*) FROM dw.dim_hora) <> 24
    THEN
        RAISE EXCEPTION 'DGT: dimensiones de tiempo no estan completamente cargadas';
    END IF;
END $$;

-- Dimension: tipo de accidente, etiquetas del diccionario de la DGT.
-- SIN_DATO es una categoria explicita para dos accidentes sin codigo.
INSERT INTO dw.dim_tipo_accidente (codigo_tipo_accidente, nombre_tipo_accidente)
VALUES
    ('1','Frontal'),
    ('2','Fronto-lateral'),
    ('3','Lateral'),
    ('4','Por alcance'),
    ('5','Multiple o en caravana'),
    ('6','Colision contra obstaculo o elemento de la via'),
    ('7','Atropello a personas'),
    ('8','Atropello a animales'),
    ('9','Vuelco'),
    ('10','Caida'),
    ('11','Solo salida de la via'),
    ('12','Salida de la via por la izquierda con colision'),
    ('13','Salida de la via por la izquierda con despenamiento'),
    ('14','Salida de la via por la izquierda con vuelco'),
    ('15','Salida de la via por la izquierda, otro tipo'),
    ('16','Salida de la via por la derecha con colision'),
    ('17','Salida de la via por la derecha con despenamiento'),
    ('18','Salida de la via por la derecha con vuelco'),
    ('19','Salida de la via por la derecha, otro tipo'),
    ('20','Otro tipo de accidente'),
    ('SIN_DATO','Tipo de accidente no informado')
ON CONFLICT (codigo_tipo_accidente) DO UPDATE
SET nombre_tipo_accidente = EXCLUDED.nombre_tipo_accidente;

-- Dimension: via, combinaciones distintas, manteniendo desconocidos como NULL.
INSERT INTO dw.dim_via (
    zona, zona_agrupada, carretera, titularidad_via, tipo_via, sentido_1f, trazado_planta, nudo
)
SELECT DISTINCT
    s.zona, s.zona_agrupada, s.carretera, s.titularidad_via, s.tipo_via, s.sentido_1f, s.trazado_planta, s.nudo
FROM staging.v_dgt_accidentes_normalizados AS s
WHERE TRUE
ON CONFLICT ON CONSTRAINT uq_dim_via DO NOTHING;

-- Dimension: ambiente, no se confunde con la climatologia mensual AEMET.
INSERT INTO dw.dim_ambiente (
    condicion_meteo, condicion_niebla, condicion_viento, condicion_firme, condicion_iluminacion, visib_restringida_por, condicion_nivel_circula
)
SELECT DISTINCT
    s.condicion_meteo, s.condicion_niebla, s.condicion_viento, s.condicion_firme, s.condicion_iluminacion, s.visib_restringida_por, s.condicion_nivel_circula
FROM staging.v_dgt_accidentes_normalizados AS s
WHERE TRUE
ON CONFLICT ON CONSTRAINT uq_dim_ambiente DO NOTHING;

-- Tabla de hechos: una fila por accidente.
INSERT INTO dw.fact_accidente (
    id_accidente_dgt,
    id_anio,
    id_mes,
    id_dia_semana,
    id_hora,
    id_municipio,
    id_via,
    id_ambiente,
    id_tipo_accidente,
    km,
    numero_accidentes,
    total_mu24h,
    total_hg24h,
    total_hl24h,
    total_victimas_24h,
    total_mu30df,
    total_hg30df,
    total_hl30df,
    total_victimas_30df,
    total_vehiculos
)
SELECT
    n.id_accidente_dgt,
    a.id_anio,
    me.id_mes,
    ds.id_dia_semana,
    h.id_hora,
    mun.id_municipio,
    v.id_via,
    e.id_ambiente,
    t.id_tipo_accidente,
    n.km,
    1,
    n.total_mu24h,
    n.total_hg24h,
    n.total_hl24h,
    n.total_victimas_24h,
    n.total_mu30df,
    n.total_hg30df,
    n.total_hl30df,
    n.total_victimas_30df,
    n.total_vehiculos
FROM staging.v_dgt_accidentes_normalizados AS n
JOIN dw.dim_anio AS a ON a.anio = n.anio
JOIN dw.dim_mes AS me ON me.numero_mes = n.mes
JOIN dw.dim_dia_semana AS ds ON ds.numero_dia = n.dia_semana
JOIN dw.dim_hora AS h ON h.hora = n.hora
JOIN dw.dim_municipio AS mun ON mun.codigo_municipio_dgt = n.codigo_municipio
JOIN dw.dim_tipo_accidente AS t ON t.codigo_tipo_accidente = n.codigo_tipo_accidente
JOIN dw.dim_via AS v ON TRUE
   AND v.zona IS NOT DISTINCT FROM n.zona
   AND v.zona_agrupada IS NOT DISTINCT FROM n.zona_agrupada
   AND v.carretera IS NOT DISTINCT FROM n.carretera
   AND v.titularidad_via IS NOT DISTINCT FROM n.titularidad_via
   AND v.tipo_via IS NOT DISTINCT FROM n.tipo_via
   AND v.sentido_1f IS NOT DISTINCT FROM n.sentido_1f
   AND v.trazado_planta IS NOT DISTINCT FROM n.trazado_planta
   AND v.nudo IS NOT DISTINCT FROM n.nudo
JOIN dw.dim_ambiente AS e ON TRUE
   AND e.condicion_meteo IS NOT DISTINCT FROM n.condicion_meteo
   AND e.condicion_niebla IS NOT DISTINCT FROM n.condicion_niebla
   AND e.condicion_viento IS NOT DISTINCT FROM n.condicion_viento
   AND e.condicion_firme IS NOT DISTINCT FROM n.condicion_firme
   AND e.condicion_iluminacion IS NOT DISTINCT FROM n.condicion_iluminacion
   AND e.visib_restringida_por IS NOT DISTINCT FROM n.visib_restringida_por
   AND e.condicion_nivel_circula IS NOT DISTINCT FROM n.condicion_nivel_circula
WHERE TRUE
ON CONFLICT (id_anio, id_accidente_dgt) DO UPDATE SET
    id_mes = EXCLUDED.id_mes,
    id_dia_semana = EXCLUDED.id_dia_semana,
    id_hora = EXCLUDED.id_hora,
    id_municipio = EXCLUDED.id_municipio,
    id_via = EXCLUDED.id_via,
    id_ambiente = EXCLUDED.id_ambiente,
    id_tipo_accidente = EXCLUDED.id_tipo_accidente,
    km = EXCLUDED.km,
    numero_accidentes = EXCLUDED.numero_accidentes,
    total_mu24h = EXCLUDED.total_mu24h,
    total_hg24h = EXCLUDED.total_hg24h,
    total_hl24h = EXCLUDED.total_hl24h,
    total_victimas_24h = EXCLUDED.total_victimas_24h,
    total_mu30df = EXCLUDED.total_mu30df,
    total_hg30df = EXCLUDED.total_hg30df,
    total_hl30df = EXCLUDED.total_hl30df,
    total_victimas_30df = EXCLUDED.total_victimas_30df,
    total_vehiculos = EXCLUDED.total_vehiculos;

-- Comprobacion final antes de confirmar la transaccion.
DO $$
DECLARE
    n INTEGER;
    n_2023 INTEGER;
    n_2024 INTEGER;
BEGIN
    SELECT COUNT(*) INTO n FROM dw.fact_accidente;
    SELECT COUNT(*) INTO n_2023 FROM dw.fact_accidente f
      JOIN dw.dim_anio a ON a.id_anio=f.id_anio WHERE a.anio=2023;
    SELECT COUNT(*) INTO n_2024 FROM dw.fact_accidente f
      JOIN dw.dim_anio a ON a.id_anio=f.id_anio WHERE a.anio=2024;

    IF n <> 7645 OR n_2023 <> 3887 OR n_2024 <> 3758 THEN
        RAISE EXCEPTION 'DGT: recuento no coincide: total %, 2023 %, 2024 %',
                        n, n_2023, n_2024;
    END IF;
END $$;

COMMIT;

-- Consultas de verificación para memoria y control de calidad.
SELECT a.anio, COUNT(*) AS accidentes,
       SUM(f.total_mu24h) AS fallecidos_24h,
       SUM(f.total_mu30df) AS fallecidos_30df
FROM dw.fact_accidente f
JOIN dw.dim_anio a ON a.id_anio=f.id_anio
GROUP BY a.anio ORDER BY a.anio;

SELECT 'hechos_accidente' AS tabla, COUNT(*) AS filas FROM dw.fact_accidente
UNION ALL SELECT 'dim_via', COUNT(*) FROM dw.dim_via
UNION ALL SELECT 'dim_ambiente', COUNT(*) FROM dw.dim_ambiente
UNION ALL SELECT 'dim_tipo_accidente', COUNT(*) FROM dw.dim_tipo_accidente;

-- Auditoria: diferencia entre el total 24h declarado y la suma de categorias.
-- Se conserva el dato original; no se corrige artificialmente.
SELECT a.anio, f.id_accidente_dgt, f.total_victimas_24h,
       f.total_mu24h + f.total_hg24h + f.total_hl24h AS suma_categorias_24h
FROM dw.fact_accidente AS f
JOIN dw.dim_anio AS a ON a.id_anio=f.id_anio
WHERE f.total_victimas_24h <>
      f.total_mu24h + f.total_hg24h + f.total_hl24h
ORDER BY a.anio, f.id_accidente_dgt;
