-- CP-14 Valores en el borde de las restricciones
-- Grupo:       Límites
-- Escenario:   Se prueban valores justo en el límite aceptado y justo fuera de él.
-- Entrada:     ver cada par de sentencias (aceptado / rechazado).
-- Operaciones: INSERT/UPDATE en paciente, valor_referencia, estudio, procesamiento y resultado.
-- Esperado:    Cada primer valor (en el límite) se acepta y cada segundo (fuera) se rechaza; un
--              resultado igual al mínimo de referencia NO es fuera de rango y uno apenas menor SÍ.
\set ON_ERROR_ROLLBACK on
SET search_path TO lab;
BEGIN;

-- 1. Fecha de nacimiento: hoy (acepta) / mañana (rechaza) / 1900-01-01 (acepta) / 1899-12-31 (rechaza)
INSERT INTO paciente (curp, nombre, apellido_paterno, fecha_nacimiento, sexo)
VALUES ('LIMA000101HCSAAA01', 'Bebé', 'Límite', current_date, 'M');
INSERT INTO paciente (curp, nombre, apellido_paterno, fecha_nacimiento, sexo)
VALUES ('LIMA000101HCSAAB02', 'Bebé', 'Futuro', current_date + 1, 'M');
INSERT INTO paciente (curp, nombre, apellido_paterno, fecha_nacimiento, sexo)
VALUES ('LIMA000101HCSAAC03', 'Persona', 'Longeva', '1900-01-01', 'F');
INSERT INTO paciente (curp, nombre, apellido_paterno, fecha_nacimiento, sexo)
VALUES ('LIMA000101HCSAAD04', 'Persona', 'Imposible', '1899-12-31', 'F');

-- 2. Rango de edad del valor de referencia: 0..120 acepta / 121 rechaza / min > max rechaza
INSERT INTO valor_referencia (id_estudio, sexo, edad_min, edad_max, valor_min, valor_max)
VALUES (3, 'F', 0, 120, 3.8, 5.2);
INSERT INTO valor_referencia (id_estudio, sexo, edad_min, edad_max, valor_min, valor_max)
VALUES (3, 'M', 0, 121, 4.3, 5.9);
INSERT INTO valor_referencia (id_estudio, sexo, edad_min, edad_max, valor_min, valor_max)
VALUES (3, 'M', 50, 40, 4.3, 5.9);
-- 3. Valor mínimo igual al máximo (rechaza) y rango que se traslapa con otro (rechaza)
INSERT INTO valor_referencia (id_estudio, sexo, edad_min, edad_max, valor_min, valor_max)
VALUES (4, 'F', 0, 120, 5, 5);
INSERT INTO valor_referencia (id_estudio, sexo, edad_min, edad_max, valor_min, valor_max)
VALUES (1, 'F', 60, 80, 11.5, 15.0);

-- 4. Precio 0 (acepta) / -0.01 (rechaza); tiempo de entrega 720 h (acepta) / 721 (rechaza)
UPDATE estudio SET precio = 0 WHERE clave = 'URO02';
UPDATE estudio SET precio = -0.01 WHERE clave = 'URO02';
UPDATE estudio SET tiempo_entrega_h = 720 WHERE clave = 'MIC05';
UPDATE estudio SET tiempo_entrega_h = 721 WHERE clave = 'MIC05';

-- 5. Intento máximo 5 (acepta) / 6 (rechaza): se cambia el intento de un procesamiento existente
SELECT id_procesamiento AS pid FROM procesamiento WHERE intento = 1 AND estado = 'terminado' LIMIT 1 \gset
UPDATE procesamiento SET intento = 5, motivo_repeticion = 'prueba de límite' WHERE id_procesamiento = :pid;
UPDATE procesamiento SET intento = 6 WHERE id_procesamiento = :pid;

-- 6. Glucosa en el borde del rango de referencia (70 a 99 mg/dL) en un paciente adulto
SET lab.motivo = 'Prueba de valores límite';
SELECT max(r.id_resultado) AS rg FROM resultado r JOIN procesamiento p USING (id_procesamiento)
JOIN solicitud_estudio se USING (id_solicitud_estudio) JOIN estudio e USING (id_estudio)
WHERE e.clave = 'QC01' AND r.estado = 'validado' \gset
UPDATE resultado SET valor_numerico = 70     WHERE id_resultado = :rg;
SELECT 'glucosa = 70' AS caso, valor_numerico, fuera_rango FROM resultado WHERE id_resultado = :rg;
UPDATE resultado SET valor_numerico = 69.999 WHERE id_resultado = :rg;
SELECT 'glucosa = 69.999' AS caso, valor_numerico, fuera_rango FROM resultado WHERE id_resultado = :rg;
UPDATE resultado SET valor_numerico = 99     WHERE id_resultado = :rg;
SELECT 'glucosa = 99' AS caso, valor_numerico, fuera_rango FROM resultado WHERE id_resultado = :rg;
UPDATE resultado SET valor_numerico = 99.001 WHERE id_resultado = :rg;
SELECT 'glucosa = 99.001' AS caso, valor_numerico, fuera_rango FROM resultado WHERE id_resultado = :rg;

-- 7. Precisión: numeric(12,4) acepta 8 enteros; 9 enteros desborda
UPDATE resultado SET valor_numerico = 99999999.9999 WHERE id_resultado = :rg;
UPDATE resultado SET valor_numerico = 100000000     WHERE id_resultado = :rg;

-- 8. Cantidad de muestras por estudio: 5 (acepta) / 6 (rechaza)
UPDATE estudio_tipo_muestra SET cantidad = 5 WHERE id_estudio = 90;
UPDATE estudio_tipo_muestra SET cantidad = 6 WHERE id_estudio = 90;

ROLLBACK;
