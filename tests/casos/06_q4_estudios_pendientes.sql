-- CP-06 (Q4) Estudios pendientes de procesamiento
-- Grupo:       Consultas requeridas (requerimiento adicional: pendientes con muestra ya tomada)
-- Escenario:   El jefe de laboratorio revisa la cola de trabajo del día.
-- Entrada:     ninguna (estado actual).
-- Operaciones: SELECT sobre v_estudios_pendientes y v_pendientes_con_muestra; EXPLAIN ANALYZE.
-- Esperado:    Se distinguen los pendientes sin muestra de los que ya tienen muestra; el plan usa
--              el índice parcial ix_se_pendientes, que solo contiene los renglones pendientes.
SET search_path TO lab;

SELECT estado, tiene_muestra, count(*) AS estudios, round(avg(horas_espera), 1) AS horas_espera_prom
FROM v_estudios_pendientes GROUP BY estado, tiene_muestra ORDER BY estado;

SELECT area, count(*) AS pendientes,
       count(*) FILTER (WHERE horas_espera > tiempo_entrega_h) AS fuera_de_tiempo
FROM v_estudios_pendientes GROUP BY area ORDER BY pendientes DESC;

-- Requerimiento adicional: estudios pendientes cuya muestra ya fue tomada
SELECT id_solicitud, clave, estudio, codigo_barras, tipo_muestra, horas_desde_toma, estado
FROM v_pendientes_con_muestra
ORDER BY horas_desde_toma DESC
LIMIT 10;

SELECT pg_size_pretty(pg_relation_size('ix_se_pendientes')) AS indice_parcial,
       pg_size_pretty(pg_relation_size('uq_se_solicitud_estudio')) AS indice_completo;

EXPLAIN (ANALYZE, COSTS OFF)
SELECT * FROM v_estudios_pendientes;
