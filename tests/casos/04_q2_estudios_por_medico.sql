-- CP-04 (Q2) Estudios solicitados por un médico
-- Grupo:       Consultas requeridas (multitabla y agregación)
-- Escenario:   El médico 1 quiere saber qué estudios pidió en los últimos 30 días.
-- Entrada:     id_medico = 1, periodo = últimos 30 días.
-- Operaciones: SELECT con GROUP BY sobre v_estudio_solicitado; EXPLAIN ANALYZE.
-- Esperado:    Conteo por estudio ordenado de mayor a menor; el plan usa ix_solicitud_medico_fecha.
SET search_path TO lab;

SELECT medico, especialidad, count(DISTINCT id_solicitud) AS solicitudes, count(*) AS estudios
FROM v_estudio_solicitado
WHERE id_medico = 1 AND fecha_solicitud >= current_date - 30
GROUP BY medico, especialidad;

SELECT clave, estudio, count(*) AS veces
FROM v_estudio_solicitado
WHERE id_medico = 1 AND fecha_solicitud >= current_date - 30
GROUP BY clave, estudio
ORDER BY veces DESC, clave
LIMIT 10;

EXPLAIN (ANALYZE, COSTS OFF)
SELECT clave, count(*) FROM v_estudio_solicitado
WHERE id_medico = 1 AND fecha_solicitud >= current_date - 30 GROUP BY clave;
