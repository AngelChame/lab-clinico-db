#!/usr/bin/env bash
# CP-22 Muchos usuarios simultáneos (prueba de carga con pgbench)
# Grupo:       Concurrencia / volumen
# Escenario:   Recepción registra solicitudes (30 %) mientras médicos y personal consultan
#              historiales (70 %), con 1, 10, 50 y 100 clientes simultáneos.
# Entrada:     tests/pgbench/recepcion.sql y tests/pgbench/consulta.sql; 20 s por nivel.
# Operaciones: pgbench -c N -j 4 -T 20; después se verifica la integridad y se limpian las
#              solicitudes de prueba.
# Esperado:    Cero transacciones fallidas en todos los niveles; las transacciones por segundo
#              crecen hasta saturar el CPU y luego la latencia aumenta; no quedan estudios
#              duplicados ni solicitudes sin estudios.
export MSYS_NO_PATHCONV=1
PSQL="docker exec -i lab_clinico_db psql -X -q -U postgres -d lab_clinico"

MAXSOL=$($PSQL -tAc "select max(id_solicitud) from lab.solicitud")
echo "Última solicitud antes de la prueba: $MAXSOL"
echo "CPU del contenedor: $(docker exec lab_clinico_db nproc) núcleos"

printf "\n%-8s %-12s %-14s %-12s %-10s\n" clientes transacciones tps latencia_ms fallidas
for C in 1 10 50 100; do
  OUT=$(docker exec lab_clinico_db pgbench -n -U postgres -d lab_clinico -c $C -j 4 -T 20 \
        -f /tests/pgbench/recepcion.sql@3 -f /tests/pgbench/consulta.sql@7 2>&1)
  TX=$(echo "$OUT"  | grep -m1 'number of transactions actually processed' | awk -F': ' '{print $2}')
  TPS=$(echo "$OUT" | grep -m1 '^tps' | awk '{print $3}')
  LAT=$(echo "$OUT" | grep -m1 'latency average' | awk '{print $4}')
  FAIL=$(echo "$OUT" | grep -m1 'number of failed transactions' | awk -F': ' '{print $2}')
  printf "%-8s %-12s %-14s %-12s %-10s\n" "$C" "$TX" "$TPS" "$LAT" "${FAIL:-0}"
  echo "$OUT" > "tests/evidencias/pgbench_c${C}.log"
done

echo
echo "Detalle de la corrida con 50 clientes:"
cat tests/evidencias/pgbench_c50.log | grep -E 'scaling|clients|duration|processed|failed|latency|tps|SQL script|weight' | head -30

echo
echo "Verificación de integridad después de la carga:"
$PSQL <<SQL
SELECT count(*) AS solicitudes_insertadas FROM lab.solicitud WHERE id_solicitud > $MAXSOL;
SELECT count(*) AS estudios_insertados FROM lab.solicitud_estudio WHERE id_solicitud > $MAXSOL;
SELECT count(*) AS solicitudes_sin_estudios
  FROM lab.solicitud s WHERE id_solicitud > $MAXSOL
   AND NOT EXISTS (SELECT 1 FROM lab.solicitud_estudio se WHERE se.id_solicitud = s.id_solicitud);
SELECT count(*) AS estudios_duplicados FROM (
  SELECT id_solicitud, id_estudio FROM lab.solicitud_estudio GROUP BY 1,2 HAVING count(*) > 1) d;
-- Limpieza de los datos de prueba
DELETE FROM lab.solicitud_estudio WHERE id_solicitud > $MAXSOL;
DELETE FROM lab.solicitud WHERE id_solicitud > $MAXSOL;
SELECT count(*) AS restantes FROM lab.solicitud WHERE id_solicitud > $MAXSOL;
SQL
