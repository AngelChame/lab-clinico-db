#!/usr/bin/env bash
# Ejecuta todos los casos de prueba y guarda la salida de cada uno como evidencia en
# tests/evidencias/<caso>.txt. Requiere la base desplegada (scripts/deploy.sh).
# Uso: ./tests/run_tests.sh            (todos)
#      ./tests/run_tests.sh 11 14      (solo los casos que empiezan con 11 o 14)
set -uo pipefail
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")/.."
mkdir -p tests/evidencias

filtro=("$@")
for f in tests/casos/*; do
  base=$(basename "$f"); caso="${base%.*}"
  if (( ${#filtro[@]} )); then
    ok=0; for p in "${filtro[@]}"; do [[ "$base" == "$p"* ]] && ok=1; done
    (( ok )) || continue
  fi
  salida="tests/evidencias/$caso.txt"
  inicio=$(date +%s)
  {
    echo "# Evidencia de $base"
    echo "# Ejecutado: $(date '+%Y-%m-%d %H:%M:%S %z') en $(docker exec lab_clinico_db psql -U postgres -tAc 'show server_version')"
    echo
  } > "$salida"
  if [[ "$base" == *.sql ]]; then
    # -a muestra cada sentencia antes de su resultado; los errores se intercalan en orden.
    docker exec lab_clinico_db sh -c "psql -X -a -U postgres -d lab_clinico -v ON_ERROR_STOP=0 -P pager=off -f /tests/casos/$base 2>&1" >> "$salida"
  else
    bash "$f" >> "$salida" 2>&1
  fi
  errores=$(grep -c '^psql:.*ERROR' "$salida")
  printf "%-45s %4ss  errores esperados/obtenidos: %s\n" "$base" "$(( $(date +%s) - inicio ))" "$errores"
done
