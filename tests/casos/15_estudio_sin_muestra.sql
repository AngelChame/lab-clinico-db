-- CP-15 Procesar un estudio que todavía no tiene muestra
-- Grupo:       Límites / reglas de negocio
-- Escenario:   Un técnico intenta procesar un estudio de hoy cuya muestra aún no se toma.
-- Entrada:     un estudio en estado 'pendiente' (sin muestra).
-- Operaciones: (a) INSERT en procesamiento; (b) se toma la muestra; (c) se reintenta.
-- Esperado:    (a) rechazo del trigger: "no tiene muestra tomada"; (b) el estudio pasa a
--              'muestra_tomada'; (c) aceptado y el estudio pasa a 'en_proceso'.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;

SELECT se.id_solicitud_estudio AS se, se.id_solicitud AS sol, se.id_estudio AS est,
       (SELECT min(ee.id_equipo) FROM estudio_equipo ee JOIN equipo q USING (id_equipo)
         WHERE ee.id_estudio = se.id_estudio AND q.estado = 'operativo') AS eq
FROM solicitud_estudio se
WHERE se.estado = 'pendiente'
  AND EXISTS (SELECT 1 FROM estudio_equipo ee WHERE ee.id_estudio = se.id_estudio)
ORDER BY se.id_solicitud_estudio LIMIT 1 \gset

SELECT id_solicitud_estudio, estado FROM solicitud_estudio WHERE id_solicitud_estudio = :se;

-- (a)
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal) VALUES (:se, :eq, 1);

-- (b) toma de muestra
INSERT INTO muestra (codigo_barras, id_solicitud, id_tipo_muestra, id_personal_toma)
SELECT 'CP15-001', :sol, id_tipo_muestra, 9 FROM estudio_tipo_muestra WHERE id_estudio = :est LIMIT 1
RETURNING id_muestra AS mid \gset
INSERT INTO solicitud_estudio_muestra VALUES (:se, :mid);
SELECT id_solicitud_estudio, estado FROM solicitud_estudio WHERE id_solicitud_estudio = :se;

-- (c)
INSERT INTO procesamiento (id_solicitud_estudio, id_equipo, id_personal) VALUES (:se, :eq, 1);
SELECT id_solicitud_estudio, estado FROM solicitud_estudio WHERE id_solicitud_estudio = :se;
SELECT codigo_barras, estado FROM muestra WHERE id_muestra = :mid;

ROLLBACK;
