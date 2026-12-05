-- CP-03 (Q1) Historial de estudios realizados por un paciente
-- Grupo:       Consultas requeridas (multitabla: solicitud, paciente, médico, solicitud_estudio, estudio)
-- Escenario:   El laboratorio consulta todo lo que se ha hecho el paciente con más visitas.
-- Entrada:     id_paciente con más solicitudes en el año.
-- Operaciones: SELECT sobre la vista v_estudio_solicitado filtrando por paciente; EXPLAIN ANALYZE.
-- Esperado:    Lista ordenada por fecha descendente; el plan usa ix_solicitud_paciente_fecha y
--              responde en milisegundos.
SET search_path TO lab;

SELECT id_paciente AS pac, count(*) AS visitas
FROM solicitud GROUP BY id_paciente ORDER BY count(*) DESC, id_paciente LIMIT 1 \gset
SELECT :pac AS id_paciente, :visitas AS visitas;

SELECT fecha_solicitud::date AS fecha, id_solicitud, clave, estudio, estado_estudio, medico
FROM v_estudio_solicitado
WHERE id_paciente = :pac
ORDER BY fecha_solicitud DESC, clave
LIMIT 20;

SELECT count(*) AS estudios_totales, count(DISTINCT id_solicitud) AS solicitudes,
       min(fecha_solicitud)::date AS primera, max(fecha_solicitud)::date AS ultima
FROM v_estudio_solicitado WHERE id_paciente = :pac;

EXPLAIN (ANALYZE, COSTS OFF)
SELECT fecha_solicitud, clave, estudio, estado_estudio, medico
FROM v_estudio_solicitado WHERE id_paciente = :pac ORDER BY fecha_solicitud DESC;
