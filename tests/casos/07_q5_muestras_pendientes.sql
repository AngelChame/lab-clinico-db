-- CP-07 (Q5) Muestras pendientes de análisis
-- Grupo:       Consultas requeridas (multitabla con subconsulta)
-- Escenario:   El área de recepción de muestras revisa qué tubos siguen sin analizarse.
-- Entrada:     ninguna (estado actual).
-- Operaciones: SELECT sobre v_muestras_pendientes; conteo por tipo; EXPLAIN ANALYZE.
-- Esperado:    Solo aparecen muestras en estado 'tomada' o 'en_analisis' con los estudios que
--              cubren; el plan usa el índice parcial ix_muestra_pendiente.
SET search_path TO lab;

SELECT tipo_muestra, estado, count(*) AS muestras, min(fecha_toma) AS mas_antigua
FROM v_muestras_pendientes GROUP BY tipo_muestra, estado ORDER BY muestras DESC;

SELECT codigo_barras, tipo_muestra, estado, fecha_toma, estudios
FROM v_muestras_pendientes ORDER BY fecha_toma LIMIT 10;

EXPLAIN (ANALYZE, COSTS OFF)
SELECT codigo_barras, fecha_toma FROM muestra
WHERE estado IN ('tomada','en_analisis') ORDER BY fecha_toma;
