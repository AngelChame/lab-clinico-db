-- Transacción de recepción: una solicitud con tres estudios.
\set pac random(1, 19600)
\set med random(1, 50)
\set e1 random(1, 33)
\set e2 random(34, 66)
\set e3 random(67, 100)
BEGIN;
INSERT INTO lab.solicitud (id_paciente, id_medico, id_personal_registro, observaciones)
VALUES (:pac, :med, 11, 'pgbench') RETURNING id_solicitud \gset
INSERT INTO lab.solicitud_estudio (id_solicitud, id_estudio, precio)
SELECT :id_solicitud, id_estudio, precio FROM lab.estudio WHERE id_estudio IN (:e1, :e2, :e3);
END;
