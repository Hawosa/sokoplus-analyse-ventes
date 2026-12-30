# Enchaîne les scripts SQL 02 à 08, puis le notebook Python. Le script 01 doit déjà avoir été lancé.
# Usage, depuis la racine du projet :
#   powershell -ExecutionPolicy Bypass -File scripts\tout_executer.ps1
param([int]$Port = 5433, [string]$Base = 'sokoplus', [string]$Psql = 'C:\Program Files\PostgreSQL\18\bin\psql.exe')

Set-Location (Split-Path $PSScriptRoot -Parent)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$env:PGCLIENTENCODING = 'UTF8'
$env:PYTHONIOENCODING = 'utf-8'

if (-not $env:PGPASSWORD) {
    $s = Read-Host 'Mot de passe PostgreSQL (utilisateur postgres)' -AsSecureString
    $env:PGPASSWORD = (New-Object Net.NetworkCredential('', $s)).Password
}
try {
    foreach ($f in '02_charger_donnees', '03_explorer_qualite', '04_nettoyer_et_modeliser', '05_controles_qualite',
                   '07_vues_powerbi', '06_analyses_metier', '08_exporter_csv_optionnel') {
        Write-Host "`n=== $f ===" -ForegroundColor Cyan
        & $Psql -w -h localhost -U postgres -p $Port -d $Base -v ON_ERROR_STOP=1 -P pager=off -q -f "02_sql/$f.sql"
        if ($LASTEXITCODE -ne 0) { Write-Host "ARRÊT : erreur dans $f" -ForegroundColor Red; exit 1 }
    }

    # Mot de passe encodé : les caractères @ : / # % sont acceptés
    $url = "postgresql+psycopg2://postgres:$([Uri]::EscapeDataString($env:PGPASSWORD))@localhost:$Port/$Base"
    if (-not (Test-Path .env)) {
        [IO.File]::WriteAllText((Join-Path (Get-Location) '.env'), "SOKOPLUS_DB_URL=$url`n")
        Write-Host "`nFichier .env créé (jamais publié sur GitHub)."
    }
    $env:SOKOPLUS_DB_URL = $url

    Write-Host "`n=== Notebook Python (environ 30 secondes) ===" -ForegroundColor Cyan
    & .venv\Scripts\python.exe -W ignore scripts\executer_notebook.py
    if ($LASTEXITCODE -ne 0) { Write-Host 'ARRÊT : erreur dans le notebook' -ForegroundColor Red; exit 1 }
    Write-Host "`nTERMINÉ : base, exports, graphiques et segments sont à jour." -ForegroundColor Green
}
finally { $env:PGPASSWORD = $null; $env:SOKOPLUS_DB_URL = $null }
