-- CP-18 Privilegios por rol
-- Grupo:       Rechazos (seguridad) / múltiples usuarios
-- Escenario:   Cada perfil intenta operaciones fuera de su función.
-- Entrada:     usuarios u_medico, u_recepcion y u_tecnico.
-- Operaciones: SELECT, INSERT, UPDATE y DELETE con SET ROLE.
-- Esperado:    El médico solo lee resultados validados (no la tabla paciente); recepción no
--              ve resultados ni borra; el técnico no ve datos de contacto ni escribe la auditoría.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;

SET ROLE u_medico;
SELECT count(*) AS resultados_visibles_medico FROM v_resultados_medico WHERE id_medico = 1;
SELECT curp, telefono FROM paciente LIMIT 1;                       -- debe fallar
UPDATE v_resultados_medico SET valor_numerico = 0 WHERE false;     -- debe fallar
RESET ROLE;

SET ROLE u_recepcion;
SELECT count(*) AS pacientes_visibles_recepcion FROM paciente;
SELECT valor_numerico FROM resultado LIMIT 1;                      -- debe fallar
DELETE FROM paciente WHERE id_paciente = 1;                        -- debe fallar
RESET ROLE;

SET ROLE u_tecnico;
SELECT id_paciente, sexo, fecha_nacimiento FROM paciente LIMIT 1; -- columnas permitidas
SELECT telefono FROM paciente LIMIT 1;                             -- debe fallar
INSERT INTO resultado_historial (id_resultado, version, operacion, estado)
VALUES (1, 99, 'UPDATE', 'validado');                              -- debe fallar
DELETE FROM procesamiento WHERE false;                             -- debe fallar
RESET ROLE;

SELECT r.rolname AS usuario, string_agg(g.rolname, ', ') AS pertenece_a
FROM pg_roles r JOIN pg_auth_members m ON m.member = r.oid JOIN pg_roles g ON g.oid = m.roleid
WHERE r.rolname LIKE 'u\_%' GROUP BY r.rolname ORDER BY 1;

ROLLBACK;
