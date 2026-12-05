#!/usr/bin/env bash
# Despliegue desde cero: borra el contenedor y el volumen, levanta
# PostgreSQL 16 y ejecuta los scripts en orden.
# Uso: ./scripts/deploy.sh            (todo)
#      ./scripts/deploy.sh --sin-datos (sin 07_seed.sql)
set -euo pipefail
export MSYS_NO_PATHCONV=1          # Git Bash en Windows: no reescribir rutas /sql/...

cd "$(dirname "$0")/.."

echo "== 1. Contenedor limpio =="
docker compose down -v --remove-orphans
docker compose up -d

echo "== 2. Esperando a PostgreSQL =="
until docker exec lab_clinico_db pg_isready -U postgres -d lab_clinico -q; do sleep 1; done
# pg_isready responde antes de que termine el arranque inicial; se confirma con una consulta.
until docker exec lab_clinico_db psql -U postgres -d lab_clinico -tAc 'select 1' >/dev/null 2>&1; do sleep 1; done
docker exec lab_clinico_db psql -U postgres -d lab_clinico -tAc 'select version()'

SCRIPTS=(01_schema 02_constraints 03_indexes 04_triggers 05_views 06_roles 07_seed)
if [[ "${1:-}" == "--sin-datos" ]]; then
  SCRIPTS=(01_schema 02_constraints 03_indexes 04_triggers 05_views 06_roles)
fi

echo "== 3. Scripts =="
for s in "${SCRIPTS[@]}"; do
  inicio=$(date +%s)
  echo "-- $s.sql"
  docker exec lab_clinico_db psql -U postgres -d lab_clinico -v ON_ERROR_STOP=1 -q -f "/sql/$s.sql"
  echo "   ($(( $(date +%s) - inicio )) s)"
done

echo "== 4. Verificación =="
docker exec lab_clinico_db psql -U postgres -d lab_clinico -c \
  "select count(*) as tablas from information_schema.tables where table_schema='lab' and table_type='BASE TABLE';"
docker exec lab_clinico_db psql -U postgres -d lab_clinico -c \
  "select pg_size_pretty(pg_database_size('lab_clinico')) as tamano_bd;"
echo "Listo. Conexión: psql -h localhost -p 5433 -U postgres -d lab_clinico"
