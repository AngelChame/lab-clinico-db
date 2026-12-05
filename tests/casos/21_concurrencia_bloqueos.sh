#!/usr/bin/env bash
# CP-21 Varias sesiones operando sobre los mismos datos
# Grupo:       Concurrencia
# Escenario:   (A) dos químicos corrigen el mismo resultado al mismo tiempo y un tercero no
#              quiere esperar; (B) dos técnicos registran la misma repetición a la vez;
#              (C) dos sesiones bloquean dos resultados en orden opuesto (interbloqueo).
# Entrada:     el resultado numérico validado más reciente; un estudio validado de hace una semana.
# Operaciones: transacciones simultáneas con SELECT ... FOR UPDATE, UPDATE, INSERT y lock_timeout.
# Esperado:    (A) la sesión 2 espera a que la 1 confirme y aplica su cambio encima (no se
#              pierde ninguna actualización; la versión sube 2 veces); la sesión 3 falla por
#              lock_timeout. (B) una repetición entra y la otra falla por uq_proc_intento.
#              (C) PostgreSQL detecta el interbloqueo y aborta una de las dos sesiones.
export MSYS_NO_PATHCONV=1
PSQL="docker exec -i lab_clinico_db psql -X -q -U postgres -d lab_clinico"

echo "=================== (A) Mismo resultado, tres sesiones ==================="
RID=$($PSQL -tAc "select max(id_resultado) from lab.resultado where estado='validado' and valor_numerico is not null")
echo "Resultado elegido: $RID"
$PSQL -c "select id_resultado, valor_numerico, estado, version from lab.resultado where id_resultado=$RID"

( $PSQL <<SQL 2>&1 | sed 's/^/[sesión 1] /'
\pset footer off
BEGIN;
SET LOCAL lab.motivo = 'Corrección sesión 1';
SELECT to_char(clock_timestamp(),'HH24:MI:SS.MS') AS t_bloquea, valor_numerico
  FROM lab.resultado WHERE id_resultado = $RID FOR UPDATE;
UPDATE lab.resultado SET valor_numerico = valor_numerico + 1 WHERE id_resultado = $RID;
SELECT pg_sleep(4);
SELECT to_char(clock_timestamp(),'HH24:MI:SS.MS') AS t_commit;
COMMIT;
SQL
) &
sleep 1

( $PSQL <<SQL 2>&1 | sed 's/^/[sesión 2] /'
\pset footer off
SELECT to_char(clock_timestamp(),'HH24:MI:SS.MS') AS t_intenta;
BEGIN;
SET LOCAL lab.motivo = 'Corrección sesión 2';
UPDATE lab.resultado SET valor_numerico = valor_numerico + 2 WHERE id_resultado = $RID
RETURNING to_char(clock_timestamp(),'HH24:MI:SS.MS') AS t_obtiene_bloqueo, valor_numerico, version;
COMMIT;
SQL
) &
sleep 1

$PSQL <<SQL 2>&1 | sed 's/^/[observador] /'
SELECT pid, wait_event_type, wait_event, state, left(query, 60) AS consulta
  FROM pg_stat_activity
 WHERE datname = 'lab_clinico' AND wait_event_type = 'Lock';
SQL

$PSQL <<SQL 2>&1 | sed 's/^/[sesión 3] /'
SET lock_timeout = '1s';
SET lab.motivo = 'Corrección sesión 3';
UPDATE lab.resultado SET valor_numerico = valor_numerico + 100 WHERE id_resultado = $RID;
SQL
wait

$PSQL -c "select id_resultado, valor_numerico, estado, version from lab.resultado where id_resultado=$RID"
$PSQL -c "select version, operacion, valor_numerico, estado, motivo from lab.resultado_historial where id_resultado=$RID order by version"

echo
echo "=================== (B) La misma repetición registrada dos veces ==================="
read SE EQ < <($PSQL -tA -F ' ' -c "
  select p.id_solicitud_estudio, p.id_equipo
    from lab.procesamiento p
    join lab.solicitud_estudio se using (id_solicitud_estudio)
    join lab.solicitud s using (id_solicitud)
   where p.intento = 1 and p.estado = 'terminado' and p.id_equipo in (4, 6)
     and s.fecha_solicitud::date = current_date - 7
     and not exists (select 1 from lab.procesamiento p2 where p2.id_solicitud_estudio = p.id_solicitud_estudio and p2.intento = 2)
   limit 1")
echo "Estudio solicitado: $SE, equipo: $EQ"

( $PSQL <<SQL 2>&1 | sed 's/^/[técnico 1] /'
BEGIN;
INSERT INTO lab.procesamiento (id_solicitud_estudio, id_equipo, id_personal, intento, motivo_repeticion)
VALUES ($SE, $EQ, 1, 2, 'Control fuera de rango (técnico 1)') RETURNING id_procesamiento, intento;
SELECT pg_sleep(3);
COMMIT;
SQL
) &
sleep 1
$PSQL <<SQL 2>&1 | sed 's/^/[técnico 2] /'
INSERT INTO lab.procesamiento (id_solicitud_estudio, id_equipo, id_personal, intento, motivo_repeticion)
VALUES ($SE, $EQ, 2, 2, 'Control fuera de rango (técnico 2)') RETURNING id_procesamiento, intento;
SQL
wait
$PSQL -c "select id_procesamiento, intento, id_personal, motivo_repeticion from lab.procesamiento where id_solicitud_estudio=$SE order by intento"
# Limpieza: la repetición de prueba no tiene resultado, el administrador la puede retirar.
$PSQL -c "delete from lab.procesamiento where id_solicitud_estudio=$SE and intento=2"

echo
echo "=================== (C) Interbloqueo ==================="
read R1 R2 < <($PSQL -tA -F ' ' -c "select min(id_resultado), max(id_resultado) from lab.resultado where estado='validado'")
echo "Resultados: $R1 y $R2 (UPDATE sin cambio de valor: solo toman el bloqueo)"
( $PSQL <<SQL 2>&1 | sed 's/^/[sesión X] /'
BEGIN;
UPDATE lab.resultado SET valor_numerico = valor_numerico WHERE id_resultado = $R1;
SELECT pg_sleep(1.5);
UPDATE lab.resultado SET valor_numerico = valor_numerico WHERE id_resultado = $R2;
COMMIT;
SQL
) &
( sleep 0.5; $PSQL <<SQL 2>&1 | sed 's/^/[sesión Y] /'
BEGIN;
UPDATE lab.resultado SET valor_numerico = valor_numerico WHERE id_resultado = $R2;
SELECT pg_sleep(1.5);
UPDATE lab.resultado SET valor_numerico = valor_numerico WHERE id_resultado = $R1;
COMMIT;
SQL
) &
wait
$PSQL -c "select deadlocks from pg_stat_database where datname='lab_clinico'"
