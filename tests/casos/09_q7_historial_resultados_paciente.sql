-- CP-09 (Q7) Historial de resultados de un paciente
-- Grupo:       Consultas requeridas (historial clínico y auditoría)
-- Escenario:   El médico revisa la evolución de la glucosa y de todos los resultados de un
--              paciente, incluidas las versiones guardadas en la auditoría.
-- Entrada:     el paciente con más resultados de glucosa en ayuno (QC01).
-- Operaciones: SELECT sobre v_resultado_detalle y resultado_historial; función de ventana LAG.
-- Esperado:    Serie cronológica con el cambio contra el valor anterior; cada resultado conserva
--              su versión preliminar (INSERT) y su validación (UPDATE).
SET search_path TO lab;

SELECT id_paciente AS pac, count(*) AS n
FROM v_resultado_detalle WHERE clave = 'QC01' AND estado_resultado = 'validado'
GROUP BY id_paciente ORDER BY count(*) DESC, id_paciente LIMIT 1 \gset

SELECT fecha_solicitud::date AS fecha, valor_numerico AS glucosa, unidad, fuera_rango,
       valor_numerico - lag(valor_numerico) OVER (ORDER BY fecha_solicitud) AS cambio
FROM v_resultado_detalle
WHERE id_paciente = :pac AND clave = 'QC01' AND estado_resultado IN ('validado','corregido')
ORDER BY fecha_solicitud;

SELECT clave, count(*) AS resultados, count(*) FILTER (WHERE fuera_rango) AS fuera_de_rango,
       max(fecha_solicitud)::date AS ultimo
FROM v_resultado_detalle WHERE id_paciente = :pac
GROUP BY clave ORDER BY resultados DESC, clave LIMIT 10;

-- Auditoría de los últimos resultados del paciente
SELECT d.clave, h.id_resultado, h.version, h.operacion, h.valor_numerico, h.valor_texto,
       h.estado, h.fecha_cambio, h.usuario_bd
FROM resultado_historial h
JOIN v_resultado_detalle d USING (id_resultado)
WHERE d.id_paciente = :pac
ORDER BY h.fecha_cambio DESC, h.version DESC
LIMIT 8;

EXPLAIN (ANALYZE, COSTS OFF)
SELECT * FROM v_resultado_detalle WHERE id_paciente = :pac;
