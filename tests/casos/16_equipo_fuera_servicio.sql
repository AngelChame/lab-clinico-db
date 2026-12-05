-- CP-16 Equipo fuera de servicio a mitad del flujo
-- Grupo:       Límites / requerimiento adicional (equipo fuera de servicio)
-- Escenario:   El equipo 5 (cobas c501) se descompuso. Un técnico intenta usarlo; después se
--              usa el equipo alterno; al final el equipo se repara.
-- Entrada:     un estudio de química con muestra tomada; equipos 5 (fuera de servicio), 4 y 1.
-- Operaciones: (a) procesar en el equipo 5; (b) procesar en el equipo 1 (no autorizado para
--              química); (c) procesar en el equipo 4; (d) reparar el equipo 5 y ver su historial.
-- Esperado:    (a) rechazo "no está operativo"; (b) rechazo "no está autorizado"; (c) aceptado;
--              (d) el trigger cierra el periodo 'fuera_servicio' y abre uno 'operativo'.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;

SELECT se.id_solicitud_estudio AS se
FROM solicitud_estudio se
WHERE se.estado = 'muestra_tomada'
  AND EXISTS (SELECT 1 FROM estudio_equipo ee WHERE ee.id_estudio = se.id_estudio AND ee.id_equipo = 5)
LIMIT 1 \gset

SELECT id_equipo, nombre, estado, estado_desde, motivo FROM v_equipo_estado WHERE id_equipo IN (1, 4, 5);

SET ROLE u_tecnico;
-- (a)
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal) VALUES (:se, 5, 4);
-- (b)
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal) VALUES (:se, 1, 4);
-- (c)
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal) VALUES (:se, 4, 4)
RETURNING id_procesamiento, id_equipo, intento;

-- (d) reparación
SET lab.motivo = 'Se reemplazó la lámpara del fotómetro; calibración aprobada';
UPDATE equipo SET estado = 'operativo' WHERE id_equipo = 5;
RESET lab.motivo;
RESET ROLE;

SELECT estado, fecha_inicio, fecha_fin, motivo
FROM equipo_estado_historial WHERE id_equipo = 5 ORDER BY fecha_inicio;

ROLLBACK;
