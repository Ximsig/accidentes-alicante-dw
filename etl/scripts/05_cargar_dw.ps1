# Carga reproducible DGT + INE + AEMET para PostgreSQL 18.
# Ejecutar desde Windows PowerShell (o desde un paso Shell de Pentaho).
# Nunca almacena contrasenas en el repositorio.
[CmdletBinding()]
param(
  [string]$HostPG = 'localhost',
  [int]$PortPG = 5432,
  [string]$UserPG = 'postgres',
  [string]$DatabasePG = 'accidentes_alicante'
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$sqlDir = Join-Path $repo 'sql'
$dataDir = Join-Path $repo 'data\processed'

# PostgreSQL CLI: usa PATH o la instalacion habitual en Windows.
$cmd = Get-Command 'psql.exe' -ErrorAction SilentlyContinue
if ($cmd) { $psql = $cmd.Source }
else {
  $psql = 'C:\Program Files\PostgreSQL\18\bin\psql.exe'
  if (-not (Test-Path -LiteralPath $psql)) {
    throw 'No se encuentra psql.exe. Instala Command Line Tools de PostgreSQL 18 o anade psql al PATH.'
  }
}
# Para automatizar sin preguntas: configurar pgpass.conf fuera del repositorio.
# Alternativa para pruebas puntuales: establecer PGPASSWORD en la sesion que inicia Spoon.
if (-not $env:PGPASSWORD -and -not (Test-Path (Join-Path $env:APPDATA 'postgresql\pgpass.conf'))) {
  throw 'Faltan credenciales no interactivas. Configura %APPDATA%\postgresql\pgpass.conf (no lo subas a Git) o PGPASSWORD solo para esta sesion.'
}

function Invoke-PsqlFile([string]$File) {
  Write-Host ('Ejecutando SQL: ' + (Split-Path $File -Leaf))
  & $psql -X -w -v ON_ERROR_STOP=1 -h $HostPG -p $PortPG -U $UserPG -d $DatabasePG -f $File
  if ($LASTEXITCODE -ne 0) { throw ('Fallo SQL (codigo '+$LASTEXITCODE+'): '+$File) }
}
function Assert-Input([string]$Filename, [char]$Delimiter, [int]$Cols, [int]$Rows) {
  $path = Join-Path $dataDir $Filename
  if (-not (Test-Path -LiteralPath $path)) { throw ('No existe el CSV: ' + $path) }
  $reader = [System.IO.File]::OpenText($path)
  try { $header = $reader.ReadLine(); if ($null -eq $header) { throw ('Archivo vacio: '+$path) } }
  finally { $reader.Dispose() }
  $header = $header.TrimStart([char]0xFEFF)
  if (($header.Split($Delimiter)).Count -ne $Cols) { throw ('Numero de columnas inesperado en '+$Filename) }
  $n = (Get-Content -LiteralPath $path | Measure-Object -Line).Lines - 1
  if ($n -ne $Rows) { throw ('Filas incorrectas en '+$Filename+': '+$n+'; se esperaban '+$Rows) }
  Write-Host ('CSV verificado: '+$Filename+'; '+$Rows+' filas; '+$Cols+' columnas')
  return $path
}

# Estos CSV son los PROCESADOS por el equipo y coinciden con el staging SQL.
# No se debe usar el CSV enriquecido de 103 columnas para staging.dgt_accidentes_raw.
$ine = Assert-Input 'INE_PROCESADO_ALICANTE_POBLACION_MUNICIPIOS_2023_2024.csv' ';' 6 282
$mensual = Assert-Input 'AEMET_PROCESADO_ALICANTE_METEO_MENSUAL_ESTACIONES_2023_2024.csv' ';' 15 48
$normales = Assert-Input 'AEMET_PROCESADO_ALICANTE_NORMALES_CLIMATICAS_1991_2020.csv' ';' 7 24
$dgt = Assert-Input 'DGT_PROCESADO_ALICANTE_ACCIDENTES_UNIFICADOS_2023_2024.csv' ',' 73 7645

# Se supone que 01, 02, 03 y 04 ya fueron ejecutados y validados en pgAdmin.
# Las siguientes creaciones son reejecutables.
foreach ($f in @('02b_cargar_dimensiones_temporales.sql', '02c_crear_staging_ine.sql', '02e_crear_staging_aemet.sql', '02g_crear_staging_dgt.sql')) {
  Invoke-PsqlFile (Join-Path $sqlDir $f)
}

# Importa las cuatro fuentes en una SOLA transaccion; el fallo revierte
# los TRUNCATE y COPY, sin dejar un staging parcialmente actualizado.
# psql en Windows puede interpretar mal rutas con tildes al ejecutar \copy.
# Copiamos temporalmente los CSV a una ruta ASCII corta y usamos solo esas copias.
$asciiBase = 'C:\ETL'
if (-not (Test-Path -LiteralPath $asciiBase)) {
  New-Item -ItemType Directory -Path $asciiBase -Force | Out-Null
}
$asciiDir = Join-Path $asciiBase ('dw_import_' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $asciiDir -Force | Out-Null

$tempSql = Join-Path ([System.IO.Path]::GetTempPath()) ('carga_staging_' + [guid]::NewGuid().ToString('N') + '.sql')
try {
  $ineCopy = Join-Path $asciiDir 'ine.csv'
  $mensualCopy = Join-Path $asciiDir 'aemet_mensual.csv'
  $normalesCopy = Join-Path $asciiDir 'aemet_normales.csv'
  $dgtCopy = Join-Path $asciiDir 'dgt.csv'
  Copy-Item -LiteralPath $ine -Destination $ineCopy -ErrorAction Stop
  Copy-Item -LiteralPath $mensual -Destination $mensualCopy -ErrorAction Stop
  Copy-Item -LiteralPath $normales -Destination $normalesCopy -ErrorAction Stop
  Copy-Item -LiteralPath $dgt -Destination $dgtCopy -ErrorAction Stop

  $csvs = @(
    @{ table='staging.ine_poblacion_raw'; filename=$ineCopy; delim=';' },
    @{ table='staging.aemet_mensual_raw'; filename=$mensualCopy; delim=';' },
    @{ table='staging.aemet_normales_raw'; filename=$normalesCopy; delim=';' },
    @{ table='staging.dgt_accidentes_raw'; filename=$dgtCopy; delim=',' }
  )
  $statements = New-Object System.Collections.Generic.List[string]
  $statements.Add('BEGIN;')
  $statements.Add('TRUNCATE TABLE staging.ine_poblacion_raw, staging.aemet_mensual_raw, staging.aemet_normales_raw, staging.dgt_accidentes_raw;')
  foreach ($item in $csvs) {
    $path = $item.filename.Replace('\','/').Replace("'", "''")
    $statements.Add(('\copy {0} FROM ''{1}'' WITH (FORMAT csv, HEADER true, DELIMITER ''{2}'', ENCODING ''UTF8'', QUOTE ''"'', ESCAPE ''"'')' -f $item.table, $path, $item.delim))
  }
  $statements.Add('COMMIT;')
  [System.IO.File]::WriteAllLines($tempSql, $statements, (New-Object System.Text.UTF8Encoding($false)))
  Invoke-PsqlFile $tempSql
}
finally {
  Remove-Item -LiteralPath $tempSql -ErrorAction SilentlyContinue
  Remove-Item -LiteralPath $asciiDir -Recurse -Force -ErrorAction SilentlyContinue
}

# Los scripts 02d, 02f y 02h incluyen sus propias validaciones y UPSERTs.
foreach ($f in @('02d_cargar_municipios_y_poblacion.sql','02f_cargar_aemet.sql','02h_cargar_dgt.sql')) {
  Invoke-PsqlFile (Join-Path $sqlDir $f)
}

# Las consultas existentes ofrecen comprobaciones detalladas.
Invoke-PsqlFile (Join-Path $sqlDir '05c_validacion_postcarga.sql')

# Ademas, esta asercion hace FALLAR el proceso si no cuadran los hechos.
$checkSql = Join-Path ([System.IO.Path]::GetTempPath()) ('validacion_dw_' + [guid]::NewGuid().ToString('N') + '.sql')
$check = @'
DO $$
BEGIN
 IF (SELECT count(*) FROM dw.fact_accidente) <> 7645
 OR (SELECT count(*) FROM dw.fact_poblacion_municipal) <> 282
 OR (SELECT count(*) FROM dw.fact_clima_mensual) <> 48
 OR (SELECT count(*) FROM dw.fact_normal_climatologica) <> 24
 OR (SELECT count(*) FROM dw.dim_municipio) <> 142
 OR (SELECT count(*) FROM dw.dim_estacion) <> 2
 THEN RAISE EXCEPTION 'No coinciden los recuentos finales esperados'; END IF;
 IF EXISTS (
   SELECT id_anio,id_accidente_dgt FROM dw.fact_accidente
   GROUP BY id_anio,id_accidente_dgt HAVING count(*) > 1
 ) THEN RAISE EXCEPTION 'Duplicados en dw.fact_accidente'; END IF;
END $$;
'@
try {
  [System.IO.File]::WriteAllText($checkSql, $check, (New-Object System.Text.UTF8Encoding($false)))
  Invoke-PsqlFile $checkSql
} finally { Remove-Item -LiteralPath $checkSql -ErrorAction SilentlyContinue }
Write-Host 'OK: carga y comprobaciones del Data Warehouse terminadas correctamente.'
