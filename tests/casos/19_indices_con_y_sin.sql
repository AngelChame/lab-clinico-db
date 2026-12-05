-- CP-19 Efecto de los índices en las consultas requeridas
-- Grupo:       Volumen (un año de operación: ~1.2 millones de filas)
-- Escenario:   Se mide el tiempo de ejecución de las consultas con sus índices y sin ellos.
-- Entrada:     las consultas Q1, Q2, Q4, Q5, Q6 y Q8 con parámetros fijos.
-- Operaciones: EXPLAIN ANALYZE (mejor de 3 corridas). Los índices se eliminan dentro de una
--              transacción que se revierte al final, así que la base queda igual.
-- Esperado:    Con índices todas responden en pocos milisegundos; sin índices recorren tablas
--              completas y tardan uno o dos órdenes de magnitud más.
SET search_path TO lab;

CREATE OR REPLACE FUNCTION pg_temp.tiempo(q text) RETURNS numeric LANGUAGE plpgsql AS $$
DECLARE j json; mejor numeric := NULL; t numeric;
BEGIN
    FOR i IN 1..3 LOOP
        EXECUTE 'EXPLAIN (ANALYZE, FORMAT JSON) ' || q INTO j;
        t := (j->0->>'Execution Time')::numeric;
        mejor := least(coalesce(mejor, t), t);
    END LOOP;
    RETURN round(mejor, 2);
END $$;

SELECT id_paciente AS pac FROM solicitud GROUP BY 1 ORDER BY count(*) DESC, 1 LIMIT 1 \gset

CREATE TEMP TABLE consultas (orden int, consulta text, sql text);
INSERT INTO consultas VALUES
 (1, 'Q1 historial de un paciente',
     'SELECT * FROM lab.v_estudio_solicitado WHERE id_paciente = ' || :pac || ' ORDER BY fecha_solicitud DESC'),
 (2, 'Q2 estudios de un médico (30 días)',
     'SELECT clave, count(*) FROM lab.v_estudio_solicitado WHERE id_medico = 7 AND fecha_solicitud >= current_date - 30 GROUP BY clave'),
 (3, 'Q4 estudios pendientes',
     'SELECT * FROM lab.v_estudios_pendientes'),
 (4, 'Q5 muestras pendientes',
     'SELECT codigo_barras, fecha_toma FROM lab.muestra WHERE estado IN (''tomada'',''en_analisis'') ORDER BY fecha_toma'),
 (5, 'Q6 procesamientos de un equipo (30 días)',
     'SELECT count(*) FROM lab.procesamiento WHERE id_equipo = 4 AND fecha_inicio >= current_date - 30'),
 (6, 'Q8 estudios de un día por área',
     'SELECT area, count(*) FROM lab.v_estudio_solicitado WHERE fecha_solicitud >= current_date - 10 AND fecha_solicitud < current_date - 9 GROUP BY area'),
 (7, 'Q7 resultados de un paciente',
     'SELECT * FROM lab.v_resultado_detalle WHERE id_paciente = ' || :pac);

CREATE TEMP TABLE medicion (orden int, con_indices_ms numeric, sin_indices_ms numeric);
INSERT INTO medicion (orden, con_indices_ms) SELECT orden, pg_temp.tiempo(sql) FROM consultas;

BEGIN;
DROP INDEX ix_solicitud_paciente_fecha, ix_solicitud_medico_fecha, ix_solicitud_fecha,
           ix_se_pendientes, ix_muestra_pendiente, ix_proc_equipo_fecha, ix_se_estudio;
UPDATE medicion m SET sin_indices_ms = pg_temp.tiempo(c.sql) FROM consultas c WHERE c.orden = m.orden;
SELECT c.consulta, m.con_indices_ms, m.sin_indices_ms,
       round(m.sin_indices_ms / nullif(m.con_indices_ms, 0), 1) AS veces_mas_lento
FROM medicion m JOIN consultas c USING (orden) ORDER BY orden;
ROLLBACK;

-- Comprobación: los índices siguen existiendo
SELECT count(*) AS indices_secundarios FROM pg_indexes WHERE schemaname = 'lab' AND indexname LIKE 'ix\_%';
