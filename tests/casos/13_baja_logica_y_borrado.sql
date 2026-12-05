-- CP-13 Eliminación de información: baja lógica y protección del historial
-- Grupo:       Eliminación / rechazos
-- Escenario:   Un paciente deja de usar el laboratorio y alguien intenta borrarlo; también se
--              intenta borrar un resultado y una entrada de auditoría.
-- Entrada:     el paciente con más visitas; uno de sus resultados.
-- Operaciones: (a) DELETE paciente; (b) DELETE resultado; (c) UPDATE/DELETE del historial;
--              (d) DELETE como recepción; (e) baja lógica activo = false; (f) el historial sigue
--              consultable; (g) DELETE de un paciente sin historial.
-- Esperado:    (a) rechazo por FK ON DELETE RESTRICT; (b)(c) rechazo por trigger; (d) rechazo por
--              permisos; (e) aceptado; (f) los resultados siguen ahí; (g) aceptado.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;

SELECT id_paciente AS pac FROM solicitud GROUP BY 1 ORDER BY count(*) DESC, 1 LIMIT 1 \gset
SELECT id_resultado AS rid FROM v_resultado_detalle WHERE id_paciente = :pac LIMIT 1 \gset

-- (a)
DELETE FROM paciente WHERE id_paciente = :pac;
-- (b)
DELETE FROM resultado WHERE id_resultado = :rid;
-- (c)
UPDATE resultado_historial SET valor_numerico = 0 WHERE id_resultado = :rid;
DELETE FROM resultado_historial WHERE id_resultado = :rid;
-- (d)
SET ROLE u_recepcion;
DELETE FROM solicitud WHERE id_paciente = :pac;
RESET ROLE;
-- (e)
UPDATE paciente SET activo = false WHERE id_paciente = :pac;
SELECT id_paciente, curp, activo FROM paciente WHERE id_paciente = :pac;
-- (f)
SELECT count(*) AS resultados_conservados FROM v_resultado_detalle WHERE id_paciente = :pac;
-- (g) un paciente recién capturado por error, sin solicitudes
INSERT INTO paciente (curp, nombre, apellido_paterno, fecha_nacimiento, sexo)
VALUES ('XEXX010101HCSXXX09', 'Registro', 'Duplicado', '2001-01-01', 'M') RETURNING id_paciente AS nuevo \gset
DELETE FROM paciente WHERE id_paciente = :nuevo;
SELECT count(*) AS sigue_existiendo FROM paciente WHERE id_paciente = :nuevo;

ROLLBACK;
