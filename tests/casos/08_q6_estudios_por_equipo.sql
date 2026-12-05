-- CP-08 (Q6) Estudios realizados por cada equipo
-- Grupo:       Consultas requeridas (LEFT JOIN y agregación)
-- Escenario:   Se evalúa la carga de cada equipo en el último mes, incluidas repeticiones, y su
--              estado actual (un equipo puede estar fuera de servicio).
-- Entrada:     periodo = últimos 30 días.
-- Operaciones: SELECT con LEFT JOIN equipo -> procesamiento y GROUP BY; EXPLAIN ANALYZE.
-- Esperado:    Aparecen los 15 equipos (incluso con 0); el equipo 5 (fuera de servicio desde
--              hace 2 días) y el 13 (en mantenimiento) muestran su estado; se usa ix_proc_equipo_fecha.
SET search_path TO lab;

SELECT q.id_equipo, q.nombre, q.modelo, q.estado,
       count(p.id_procesamiento) AS procesamientos,
       count(*) FILTER (WHERE p.es_repeticion) AS repeticiones,
       count(DISTINCT se.id_estudio) AS tipos_estudio
FROM equipo q
LEFT JOIN procesamiento p     ON p.id_equipo = q.id_equipo AND p.fecha_inicio >= current_date - 30
LEFT JOIN solicitud_estudio se ON se.id_solicitud_estudio = p.id_solicitud_estudio
GROUP BY q.id_equipo, q.nombre, q.modelo, q.estado
ORDER BY q.id_equipo;

-- Estudios sin equipo (manuales) en el mismo periodo
SELECT e.clave, e.nombre, count(*) AS procesamientos_manuales
FROM procesamiento p JOIN solicitud_estudio se USING (id_solicitud_estudio) JOIN estudio e USING (id_estudio)
WHERE p.id_equipo IS NULL AND p.fecha_inicio >= current_date - 30
GROUP BY e.clave, e.nombre ORDER BY 3 DESC;

SELECT * FROM v_equipo_estado WHERE estado <> 'operativo';

EXPLAIN (ANALYZE, COSTS OFF)
SELECT count(*) FROM procesamiento WHERE id_equipo = 4 AND fecha_inicio >= current_date - 30;
