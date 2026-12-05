-- CP-17 Datos que deben ser rechazados por las restricciones
-- Grupo:       Rechazos
-- Escenario:   Se intentan capturas inválidas típicas de una recepción con prisa.
-- Entrada:     ver cada sentencia.
-- Operaciones: INSERT/UPDATE inválidos (cada uno en su propio punto de guardado).
-- Esperado:    Todas fallan con el nombre de la restricción violada; al final no se insertó nada.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;
SELECT count(*) AS pacientes_antes FROM paciente \gset

-- 1. FK inexistente: paciente y médico que no existen
INSERT INTO solicitud (id_paciente, id_medico) VALUES (999999, 1);
INSERT INTO solicitud (id_paciente, id_medico) VALUES (1, 999);
-- 2. FK inexistente: estudio que no existe
INSERT INTO solicitud_estudio (id_solicitud, id_estudio, precio) VALUES (1, 999, 100);
-- 3. CURP duplicada
INSERT INTO paciente (curp, nombre, apellido_paterno, fecha_nacimiento, sexo)
SELECT curp, 'Otro', 'Paciente', '1990-01-01', 'M' FROM paciente WHERE id_paciente = 1;
-- 4. CURP con formato inválido
INSERT INTO paciente (curp, nombre, apellido_paterno, fecha_nacimiento, sexo)
VALUES ('ABC123', 'Formato', 'Malo', '1990-01-01', 'M');
-- 5. Sexo inválido
INSERT INTO paciente (curp, nombre, apellido_paterno, fecha_nacimiento, sexo)
VALUES ('SEXO900101HCSXXX01', 'Sexo', 'Inválido', '1990-01-01', 'X');
-- 6. Estado inválido de una solicitud
UPDATE solicitud SET estado = 'terminada' WHERE id_solicitud = 1;
-- 7. Cédula de médico duplicada y con formato inválido
INSERT INTO medico (cedula_profesional, nombre, apellidos, especialidad)
SELECT cedula_profesional, 'Dr', 'Duplicado', 'Medicina general' FROM medico WHERE id_medico = 1;
INSERT INTO medico (cedula_profesional, nombre, apellidos, especialidad)
VALUES ('12AB', 'Dr', 'Cédula Mala', 'Medicina general');
-- 8. El mismo estudio dos veces en la misma solicitud
INSERT INTO solicitud_estudio (id_solicitud, id_estudio, precio)
SELECT id_solicitud, id_estudio, precio FROM solicitud_estudio ORDER BY 1 LIMIT 1;
-- 9. Muestra rechazada sin motivo
UPDATE muestra SET estado = 'rechazada' WHERE id_muestra = 1;
-- 10. Número de serie de equipo duplicado
INSERT INTO equipo (numero_serie, nombre, marca, modelo, area, fecha_adquisicion)
SELECT numero_serie, 'Copia', 'X', 'Y', 'hematologia', current_date FROM equipo WHERE id_equipo = 1;
-- 11. Resultado sin valor
INSERT INTO resultado (id_procesamiento) SELECT max(id_procesamiento) FROM procesamiento;
-- 12. Resultado validado sin químico que lo valide
UPDATE resultado SET estado = 'validado', id_personal_valida = NULL
 WHERE id_resultado = (SELECT min(id_resultado) FROM resultado WHERE estado = 'preliminar');
-- 13. Químico sin cédula
INSERT INTO personal (numero_empleado, nombre, apellidos, puesto) VALUES ('EMP-099', 'Sin', 'Cédula', 'quimico');
-- 14. Teléfono con letras y correo sin dominio
UPDATE paciente SET telefono = '96112345AB' WHERE id_paciente = 1;
UPDATE paciente SET email = 'correo-sin-arroba' WHERE id_paciente = 1;
-- 15. Dos resultados para el mismo procesamiento
INSERT INTO resultado (id_procesamiento, valor_numerico)
SELECT id_procesamiento, 1 FROM resultado ORDER BY id_resultado LIMIT 1;

SELECT count(*) - :pacientes_antes AS pacientes_insertados FROM paciente;
ROLLBACK;
