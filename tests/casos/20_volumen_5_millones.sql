-- CP-20 Incremento considerable del volumen: 5 millones de resultados
-- Grupo:       Volumen (escenario x10)
-- Escenario:   El laboratorio crece 10 veces (~1.65 millones de resultados al año). Se simulan
--              3 años de ese volumen: 5 millones de filas en una tabla de resultados.
-- Entrada:     5,000,000 de filas generadas con generate_series (3 años, 200 mil pacientes).
-- Operaciones: carga en una tabla normal y en una particionada por mes; consultas por periodo y
--              por paciente sin índice, con B-tree, con BRIN y con poda de particiones.
-- Esperado:    Sin índice, cada consulta recorre las 5 M de filas (cientos de ms); con índice o
--              con particiones responde en pocos ms. BRIN ocupa una fracción mínima del B-tree.
SET search_path TO lab;
\timing on

DROP SCHEMA IF EXISTS vol CASCADE;
CREATE SCHEMA vol;

CREATE TABLE vol.resultado_plano (
    id          bigint       NOT NULL,
    id_paciente integer      NOT NULL,
    id_estudio  smallint     NOT NULL,
    fecha       timestamptz  NOT NULL,
    valor       numeric(12,4),
    estado      varchar(10)  NOT NULL
);

-- Carga de 5 millones (orden cronológico, como se insertarían en la operación real)
INSERT INTO vol.resultado_plano
SELECT n,
       1 + floor(random() * 200000)::int,
       1 + floor(random() * 100)::int,
       timestamptz '2024-01-01 07:00' + (n / 5000000.0) * interval '1095 days',
       round((random() * 200)::numeric, 2),
       'validado'
FROM generate_series(1, 5000000) n;
ALTER TABLE vol.resultado_plano ADD PRIMARY KEY (id);

-- Misma información en una tabla particionada por mes (36 particiones)
CREATE TABLE vol.resultado_part (LIKE vol.resultado_plano) PARTITION BY RANGE (fecha);
DO $$
DECLARE d date := '2024-01-01';
BEGIN
    WHILE d < '2027-01-01' LOOP
        EXECUTE format('CREATE TABLE vol.resultado_part_%s PARTITION OF vol.resultado_part
                        FOR VALUES FROM (%L) TO (%L)', to_char(d, 'YYYYMM'), d, d + interval '1 month');
        d := d + interval '1 month';
    END LOOP;
END $$;
INSERT INTO vol.resultado_part SELECT * FROM vol.resultado_plano;

VACUUM ANALYZE vol.resultado_plano;
VACUUM ANALYZE vol.resultado_part;

SELECT 'resultado_plano' AS tabla, count(*) AS filas,
       pg_size_pretty(pg_total_relation_size('vol.resultado_plano')) AS tamano
FROM vol.resultado_plano
UNION ALL
SELECT 'resultado_part (36 particiones)', count(*),
       pg_size_pretty((SELECT sum(pg_total_relation_size(inhrelid)) FROM pg_inherits
                        WHERE inhparent = 'vol.resultado_part'::regclass)::bigint)
FROM vol.resultado_part;

CREATE OR REPLACE FUNCTION pg_temp.tiempo(q text) RETURNS numeric LANGUAGE plpgsql AS $$
DECLARE j json; mejor numeric := NULL; t numeric;
BEGIN
    FOR i IN 1..3 LOOP
        EXECUTE 'EXPLAIN (ANALYZE, FORMAT JSON) ' || q INTO j;
        t := (j->0->>'Execution Time')::numeric;
        mejor := least(coalesce(mejor, t), t);
    END LOOP;
    RETURN round(mejor, 2);
END $$;

CREATE TEMP TABLE m (orden serial, prueba text, ms numeric, indice text);

-- Consulta por periodo (un mes) -------------------------------------
INSERT INTO m (prueba, ms) VALUES
 ('Mes completo: tabla normal sin índice',
  pg_temp.tiempo($q$SELECT count(*), avg(valor) FROM vol.resultado_plano
                    WHERE fecha >= '2025-06-01' AND fecha < '2025-07-01'$q$)),
 ('Mes completo: tabla particionada sin índice (poda)',
  pg_temp.tiempo($q$SELECT count(*), avg(valor) FROM vol.resultado_part
                    WHERE fecha >= '2025-06-01' AND fecha < '2025-07-01'$q$));

CREATE INDEX ix_vol_fecha_btree ON vol.resultado_plano (fecha);
INSERT INTO m (prueba, ms, indice) VALUES
 ('Mes completo: tabla normal + B-tree(fecha)',
  pg_temp.tiempo($q$SELECT count(*), avg(valor) FROM vol.resultado_plano
                    WHERE fecha >= '2025-06-01' AND fecha < '2025-07-01'$q$),
  pg_size_pretty(pg_relation_size('vol.ix_vol_fecha_btree'))),
 ('Un día: tabla normal + B-tree(fecha)',
  pg_temp.tiempo($q$SELECT count(*), avg(valor) FROM vol.resultado_plano
                    WHERE fecha >= '2025-06-10' AND fecha < '2025-06-11'$q$),
  pg_size_pretty(pg_relation_size('vol.ix_vol_fecha_btree')));
DROP INDEX vol.ix_vol_fecha_btree;

CREATE INDEX ix_vol_fecha_brin ON vol.resultado_plano USING brin (fecha);
INSERT INTO m (prueba, ms, indice) VALUES
 ('Mes completo: tabla normal + BRIN(fecha)',
  pg_temp.tiempo($q$SELECT count(*), avg(valor) FROM vol.resultado_plano
                    WHERE fecha >= '2025-06-01' AND fecha < '2025-07-01'$q$),
  pg_size_pretty(pg_relation_size('vol.ix_vol_fecha_brin'))),
 ('Un día: tabla normal + BRIN(fecha)',
  pg_temp.tiempo($q$SELECT count(*), avg(valor) FROM vol.resultado_plano
                    WHERE fecha >= '2025-06-10' AND fecha < '2025-06-11'$q$),
  pg_size_pretty(pg_relation_size('vol.ix_vol_fecha_brin')));

-- Consulta por paciente ---------------------------------------------
INSERT INTO m (prueba, ms) VALUES
 ('Historial de un paciente: sin índice',
  pg_temp.tiempo('SELECT * FROM vol.resultado_plano WHERE id_paciente = 12345'));
CREATE INDEX ix_vol_paciente ON vol.resultado_plano (id_paciente, fecha);
INSERT INTO m (prueba, ms, indice) VALUES
 ('Historial de un paciente: B-tree(id_paciente, fecha)',
  pg_temp.tiempo('SELECT * FROM vol.resultado_plano WHERE id_paciente = 12345'),
  pg_size_pretty(pg_relation_size('vol.ix_vol_paciente'))),
 ('Historial de un paciente: tabla particionada sin índice',
  pg_temp.tiempo('SELECT * FROM vol.resultado_part WHERE id_paciente = 12345'), NULL);

SELECT orden, prueba, ms AS tiempo_ms, indice AS tamano_indice FROM m ORDER BY orden;

-- Mantenimiento: borrar un mes viejo (retención) en cada esquema
BEGIN;
DELETE FROM vol.resultado_plano WHERE fecha < '2024-02-01';
ROLLBACK;
BEGIN;
ALTER TABLE vol.resultado_part DETACH PARTITION vol.resultado_part_202401;
DROP TABLE vol.resultado_part_202401;
ROLLBACK;

DROP SCHEMA vol CASCADE;
