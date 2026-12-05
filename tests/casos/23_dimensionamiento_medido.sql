-- CP-23 Dimensionamiento con tamaños reales
-- Grupo:       Volumen (crecimiento a mediano plazo)
-- Escenario:   Con un año de operación cargado se mide el espacio real por tabla y se proyecta
--              a 1, 3 y 5 años en el escenario base y en el escenario x10.
-- Entrada:     la base después de 07_seed.sql (un año de datos).
-- Operaciones: pg_total_relation_size, pg_relation_size, pg_indexes_size, conteos.
-- Esperado:    Bytes por fila de cada tabla y una proyección; la base de un año ocupa cientos de
--              MB y a 5 años en x10 decenas de GB, dentro de lo que maneja un servidor modesto.
SET search_path TO lab;
VACUUM ANALYZE;

CREATE TEMP TABLE tam AS
SELECT c.relname AS tabla,
       c.reltuples::bigint AS filas,
       pg_relation_size(c.oid) AS datos,
       pg_indexes_size(c.oid) AS indices,
       pg_total_relation_size(c.oid) AS total
FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'lab' AND c.relkind = 'r';

SELECT tabla, filas,
       pg_size_pretty(datos) AS datos, pg_size_pretty(indices) AS indices, pg_size_pretty(total) AS total,
       CASE WHEN filas > 0 THEN round(total::numeric / filas) END AS bytes_por_fila
FROM tam ORDER BY total DESC;

SELECT sum(filas) AS filas_totales, pg_size_pretty(sum(datos)) AS datos,
       pg_size_pretty(sum(indices)) AS indices, pg_size_pretty(sum(total)) AS total,
       pg_size_pretty(pg_database_size(current_database())) AS base_completa
FROM tam;

-- Proyección: las tablas transaccionales crecen al ritmo del año simulado; los catálogos casi no.
WITH anual AS (
    SELECT sum(total) FILTER (WHERE tabla IN ('solicitud','solicitud_estudio','muestra',
               'solicitud_estudio_muestra','procesamiento','resultado','resultado_historial',
               'paciente','antecedente_paciente')) AS crece,
           sum(total) FILTER (WHERE tabla NOT IN ('solicitud','solicitud_estudio','muestra',
               'solicitud_estudio_muestra','procesamiento','resultado','resultado_historial',
               'paciente','antecedente_paciente')) AS fijo
    FROM tam)
SELECT escenario, anios,
       pg_size_pretty((fijo + crece * factor * anios)::bigint) AS tamano_estimado,
       pg_size_pretty((fijo + crece * factor * anios * 2.5)::bigint) AS con_wal_y_respaldos
FROM anual,
     (VALUES ('base (150 pacientes/día)', 1.0), ('x10 (1,500 pacientes/día)', 10.0)) e(escenario, factor),
     (VALUES (1), (3), (5)) a(anios)
ORDER BY factor, anios;

-- Filas por día en el año simulado
SELECT round(count(*) / 365.0) AS solicitudes_dia,
       (SELECT round(count(*) / 365.0) FROM solicitud_estudio) AS estudios_dia,
       (SELECT round(count(*) / 365.0) FROM resultado) AS resultados_dia
FROM solicitud;
