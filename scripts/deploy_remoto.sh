#!/usr/bin/env bash
# Despliegue en un PostgreSQL remoto (por ejemplo Amazon RDS).
# Ejecuta los scripts de sql/ en orden contra el servidor indicado en las
# variables de entorno estándar de PostgreSQL:
#
#   export PGHOST=lab-clinico.xxxxxxxx.us-east-1.rds.amazonaws.com
#   export PGPORT=5432 PGUSER=lab_owner PGDATABASE=lab_clinico
#   export PGPASSWORD='...'  PGSSLMODE=require
#   ./scripts/deploy_remoto.sh              (todo)
#   ./scripts/deploy_remoto.sh --sin-datos  (sin 07_seed.sql)
#
# Si psql no está instalado, se usa el cliente de la imagen postgres:16 con Docker.
set -euo pipefail
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")/.."

: "${PGHOST:?Define PGHOST (endpoint de la instancia)}"
: "${PGUSER:?Define PGUSER}"
: "${PGDATABASE:?Define PGDATABASE}"
export PGPORT="${PGPORT:-5432}" PGSSLMODE="${PGSSLMODE:-require}"

if command -v psql >/dev/null 2>&1; then
  PSQL=(psql); DIR=sql
else
  PSQL=(docker run --rm -i -e PGHOST -e PGPORT -e PGUSER -e PGPASSWORD -e PGDATABASE -e PGSSLMODE
        -v "$(pwd -W 2>/dev/null || pwd)/sql:/sql:ro" postgres:16 psql); DIR=/sql
fi

echo "== 1. Conexión =="
"${PSQL[@]}" -X -tAc "select version()"

SCRIPTS=(01_schema 02_constraints 03_indexes 04_triggers 05_views 06_roles 07_seed)
[[ "${1:-}" == "--sin-datos" ]] && SCRIPTS=(01_schema 02_constraints 03_indexes 04_triggers 05_views 06_roles)

echo "== 2. Scripts =="
for s in "${SCRIPTS[@]}"; do
  inicio=$(date +%s)
  echo "-- $s.sql"
  "${PSQL[@]}" -X -v ON_ERROR_STOP=1 -q -f "$DIR/$s.sql"
  echo "   ($(( $(date +%s) - inicio )) s)"
done

echo "== 3. Verificación =="
"${PSQL[@]}" -X -c "select count(*) as tablas from information_schema.tables where table_schema='lab' and table_type='BASE TABLE';"
"${PSQL[@]}" -X -c "select pg_size_pretty(pg_database_size(current_database())) as tamano_bd;"
echo "Listo."
