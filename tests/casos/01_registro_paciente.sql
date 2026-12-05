-- CP-01 Registro de un paciente nuevo con antecedentes
-- Grupo:       Datos válidos (registro y consulta)
-- Escenario:   Llega un paciente por primera vez; recepción lo registra con un antecedente.
-- Entrada:     CURP GOLM850214MCSNPR07, María González López, F, 1985-02-14, alergia a penicilina.
-- Operaciones: INSERT en paciente y antecedente_paciente como u_recepcion; SELECT con JOIN.
-- Esperado:    Se insertan ambos renglones, el id se genera solo, activo = true y fecha_registro = ahora.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;
SET ROLE u_recepcion;

INSERT INTO paciente (curp, nombre, apellido_paterno, apellido_materno, fecha_nacimiento, sexo, telefono, email)
VALUES ('GOLM850214MCSNPR07', 'María', 'González', 'López', '1985-02-14', 'F', '9611234567', 'maria.gonzalez@correo.mx')
RETURNING id_paciente, curp, activo, fecha_registro \gset

INSERT INTO antecedente_paciente (id_paciente, tipo, descripcion)
VALUES (:id_paciente, 'alergia', 'Alergia a penicilina');

SELECT p.id_paciente, p.curp, p.nombre, p.apellido_paterno, p.sexo, p.activo,
       a.tipo, a.descripcion
FROM paciente p JOIN antecedente_paciente a ON a.id_paciente = p.id_paciente
WHERE p.curp = 'GOLM850214MCSNPR07';

-- Búsqueda por apellido como lo haría recepción (usa ix_paciente_nombre)
SELECT id_paciente, curp, nombre, apellido_paterno, apellido_materno
FROM paciente
WHERE lower(apellido_paterno) = 'gonzález' AND lower(apellido_materno) = 'lópez' AND lower(nombre) = 'maría'
ORDER BY id_paciente DESC LIMIT 5;

RESET ROLE;
ROLLBACK;
