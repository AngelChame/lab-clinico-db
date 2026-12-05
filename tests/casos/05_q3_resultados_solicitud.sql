-- CP-05 (Q3) Resultados asociados a una solicitud
-- Grupo:       Consultas requeridas (multitabla: resultado, procesamiento, solicitud_estudio, estudio, equipo)
-- Escenario:   Se imprime el informe de una solicitud que tuvo un estudio repetido.
-- Entrada:     la solicitud más reciente con una repetición (intento 2).
-- Operaciones: SELECT sobre v_resultado_detalle; resumen por estado.
-- Esperado:    Aparecen todos los estudios; el repetido muestra el intento 1 'anulado' y el
--              intento 2 'validado' con su motivo; se marca fuera_rango donde aplica.
SET search_path TO lab;

SELECT max(id_solicitud) AS sol FROM v_resultado_detalle WHERE es_repeticion \gset

SELECT s.id_solicitud, s.fecha_solicitud::date, p.curp, s.estado
FROM solicitud s JOIN paciente p USING (id_paciente) WHERE s.id_solicitud = :sol;

SELECT clave, estudio, intento, equipo, valor_numerico, valor_texto, unidad, fuera_rango,
       estado_resultado, motivo_repeticion
FROM v_resultado_detalle
WHERE id_solicitud = :sol
ORDER BY clave, intento;

EXPLAIN (ANALYZE, COSTS OFF)
SELECT * FROM v_resultado_detalle WHERE id_solicitud = :sol;
