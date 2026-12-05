# Despliegue desde cero en Windows PowerShell (equivalente a deploy.sh).
# Uso: .\scripts\deploy.ps1            (todo)
#      .\scripts\deploy.ps1 -SinDatos  (sin 07_seed.sql)
param([switch]$SinDatos)
$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')

Write-Host '== 1. Contenedor limpio =='
docker compose down -v --remove-orphans
docker compose up -d

Write-Host '== 2. Esperando a PostgreSQL =='
do { Start-Sleep -Seconds 1; docker exec lab_clinico_db psql -U postgres -d lab_clinico -tAc 'select 1' *> $null } while ($LASTEXITCODE -ne 0)
docker exec lab_clinico_db psql -U postgres -d lab_clinico -tAc 'select version()'

$scripts = '01_schema','02_constraints','03_indexes','04_triggers','05_views','06_roles','07_seed'
if ($SinDatos) { $scripts = $scripts[0..5] }

Write-Host '== 3. Scripts =='
foreach ($s in $scripts) {
    $t = Measure-Command {
        docker exec lab_clinico_db psql -U postgres -d lab_clinico -v ON_ERROR_STOP=1 -q -f "/sql/$s.sql" | Out-Host
    }
    if ($LASTEXITCODE -ne 0) { throw "Falló $s.sql" }
    Write-Host ("-- {0}.sql ({1:N1} s)" -f $s, $t.TotalSeconds)
}

Write-Host '== 4. Verificación =='
docker exec lab_clinico_db psql -U postgres -d lab_clinico -c "select count(*) as tablas from information_schema.tables where table_schema='lab' and table_type='BASE TABLE';"
docker exec lab_clinico_db psql -U postgres -d lab_clinico -c "select pg_size_pretty(pg_database_size('lab_clinico')) as tamano_bd;"
Write-Host 'Listo. Conexión: psql -h localhost -p 5433 -U postgres -d lab_clinico'
