-- CP-10 (Q8) Estudios realizados durante un periodo determinado
-- Grupo:       Consultas requeridas (reporte por rango de fechas)
-- Escenario:   La dirección pide el reporte del mes de noviembre de 2026 por área, y la
--              producción semanal.
-- Entrada:     periodo [2026-11-01, 2026-12-01).
-- Operaciones: SELECT con rango de fechas, GROUP BY, date_trunc; EXPLAIN ANALYZE.
-- Esperado:    Totales por área e ingresos; el plan filtra con ix_solicitud_fecha.
SET search_path TO lab;

SELECT area, count(*) AS estudios, count(*) FILTER (WHERE estado_estudio = 'validado') AS validados,
       sum(precio) AS ingresos
FROM v_estudio_solicitado
WHERE fecha_solicitud >= '2026-11-01' AND fecha_solicitud < '2026-12-01'
GROUP BY ROLLUP (area)
ORDER BY area NULLS LAST;

SELECT date_trunc('week', fecha_solicitud)::date AS semana, count(DISTINCT id_solicitud) AS solicitudes,
       count(*) AS estudios
FROM v_estudio_solicitado
WHERE fecha_solicitud >= '2026-11-01' AND fecha_solicitud < '2026-12-01'
GROUP BY 1 ORDER BY 1;

EXPLAIN (ANALYZE, COSTS OFF)
SELECT area, count(*) FROM v_estudio_solicitado
WHERE fecha_solicitud >= '2026-11-01' AND fecha_solicitud < '2026-12-01' GROUP BY area;
