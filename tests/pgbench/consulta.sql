-- Consulta típica de lectura: historial de resultados de un paciente al azar.
\set pac random(1, 19600)
SELECT clave, valor_numerico, valor_texto, fuera_rango, fecha_solicitud
FROM lab.v_resultado_detalle WHERE id_paciente = :pac ORDER BY fecha_solicitud DESC LIMIT 50;
