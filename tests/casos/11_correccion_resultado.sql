-- CP-11 Corrección de un resultado ya validado (historial de modificaciones)
-- Grupo:       Actualización de información / requerimiento adicional
-- Escenario:   Se detecta un error de captura en un resultado validado y se corrige.
-- Entrada:     el resultado validado más reciente de glucosa; nuevo valor = valor + 10.
-- Operaciones: (a) UPDATE sin motivo; (b) UPDATE con SET lab.motivo; (c) consulta del historial.
-- Esperado:    (a) se rechaza: un resultado validado exige motivo; (b) se acepta, el estado pasa
--              a 'corregido', la versión sube a 3 y fuera_rango se recalcula; (c) el historial
--              conserva las 3 versiones con el valor anterior intacto.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;

SELECT r.id_resultado AS rid, r.valor_numerico AS valor_original
FROM resultado r JOIN procesamiento p USING (id_procesamiento)
JOIN solicitud_estudio se USING (id_solicitud_estudio) JOIN estudio e USING (id_estudio)
WHERE e.clave = 'QC01' AND r.estado = 'validado'
ORDER BY r.id_resultado DESC LIMIT 1 \gset

SELECT id_resultado, valor_numerico, fuera_rango, estado, version FROM resultado WHERE id_resultado = :rid;

SET ROLE u_tecnico;

-- (a) Sin motivo: debe fallar
UPDATE resultado SET valor_numerico = valor_numerico + 10 WHERE id_resultado = :rid;

-- (b) Con motivo
SET lab.motivo = 'Error de transcripción detectado por el químico responsable';
UPDATE resultado SET valor_numerico = valor_numerico + 10 WHERE id_resultado = :rid;
RESET lab.motivo;
RESET ROLE;

SELECT id_resultado, valor_numerico, fuera_rango, estado, version FROM resultado WHERE id_resultado = :rid;

-- (c) Historial completo
SELECT version, operacion, valor_numerico, estado, motivo, usuario_bd
FROM resultado_historial WHERE id_resultado = :rid ORDER BY version;

ROLLBACK;
