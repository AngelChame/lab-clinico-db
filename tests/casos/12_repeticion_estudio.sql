-- CP-12 Repetición de un estudio con resultado inconsistente
-- Grupo:       Actualización / requerimiento adicional (repeticiones)
-- Escenario:   Un resultado preliminar de potasio es inconsistente; se anula y se repite.
-- Entrada:     un estudio de ayer con resultado preliminar.
-- Operaciones: (a) intento 2 sin motivo; (b) intento 3 sin existir el 2; (c) anulación del
--              intento 1 y registro correcto del intento 2 con motivo; (d) resultado nuevo.
-- Esperado:    (a) rechazo por ck_proc_motivo_repeticion; (b) rechazo por el trigger
--              (no existe el intento anterior); (c) aceptado, es_repeticion = true;
--              (d) el estudio queda validado y el intento 1 sigue en el historial como 'anulado'.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;

SELECT r.id_resultado AS rid, p.id_solicitud_estudio AS se, p.id_equipo AS eq
FROM resultado r JOIN procesamiento p USING (id_procesamiento)
WHERE r.estado = 'preliminar' AND p.id_equipo IS NOT NULL
ORDER BY r.id_resultado LIMIT 1 \gset

SELECT pr.intento, pr.estado, r.valor_numerico, r.estado AS estado_resultado
FROM procesamiento pr JOIN resultado r USING (id_procesamiento) WHERE pr.id_solicitud_estudio = :se;

SET ROLE u_tecnico;

-- (a) repetición sin motivo
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal, intento)
VALUES (:se, :eq, 3, 2);

-- (b) intento 3 sin intento 2
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal, intento, motivo_repeticion)
VALUES (:se, :eq, 3, 3, 'Prueba de salto de intento');

-- (c) anular el intento 1 y registrar la repetición
SET lab.motivo = 'Resultado inconsistente con el historial del paciente';
UPDATE resultado SET estado = 'anulado' WHERE id_resultado = :rid;
UPDATE procesamiento SET estado = 'fallido', fecha_fin = now()
 WHERE id_solicitud_estudio = :se AND intento = 1;
RESET lab.motivo;

INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal, intento, motivo_repeticion)
VALUES (:se, :eq, 3, 2, 'Resultado inconsistente con el historial del paciente')
RETURNING id_procesamiento AS p2, intento, es_repeticion \gset

-- (d) resultado del intento 2 y validación
INSERT INTO resultado (id_procesamiento, valor_numerico, estado, id_personal_valida, fecha_validacion)
VALUES (:p2, 4.2, 'validado', 8, now());
RESET ROLE;

SELECT pr.intento, pr.es_repeticion, pr.estado, pr.motivo_repeticion, r.valor_numerico, r.estado AS estado_resultado
FROM procesamiento pr JOIN resultado r USING (id_procesamiento)
WHERE pr.id_solicitud_estudio = :se ORDER BY pr.intento;

SELECT estado FROM solicitud_estudio WHERE id_solicitud_estudio = :se;

SELECT h.id_resultado, h.version, h.operacion, h.valor_numerico, h.estado, h.motivo
FROM resultado_historial h JOIN resultado r USING (id_resultado)
JOIN procesamiento pr USING (id_procesamiento)
WHERE pr.id_solicitud_estudio = :se ORDER BY h.id_historial;

ROLLBACK;
