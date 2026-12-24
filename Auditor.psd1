
function Get-LengthFolder {
    param (
        [Parameter(Mandatory)]
        $Path
        
        
    )
    $GetTotalLength = (Get-ChildItem -LiteralPath $Path -Recurse -file -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).sum /1gb
    

    return [math]::Round($GetTotalLength,4)
}

function Get-LargestFolder {
    [CmdletBinding(SupportsShouldProcess=$True, ConfirmImpact='Low')]
    param (
        # Parameter help description

        [Parameter(Mandatory, ValueFromPipeline=$True)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [int]$Number = 10,

        [switch]$HiddenElements = $false
    )

    process {
        # Configuramos los parámetros base de Get-ChildItem
        $gciParams = @{
            LiteralPath = $Path
            Directory   = $true
        }

        if ($HiddenElements) {
            $gciParams['Force'] = $true
        } else {
            $gciParams['Exclude'] = ".*"
        }

        Get-ChildItem @gciParams | ForEach-Object {
            [PSCustomObject]@{
                Folder    = $_.Name
                Length_GB = Get-LengthFolder -Path $_.FullName
            }
        } | Sort-Object -Property Length_GB -Descending | Select-Object -First $Number
    }#Process
    
}#Function

function Get-DuplicateFile {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        [string]$Filter = "*",

        [ValidateSet("MD5", "SHA1", "SHA256")]
        [string]$Algorithm = "SHA256",

        [switch]$Recurse
    )
    begin{
        $gciParams = @{
            LiteralPath = $Path
            File        = $true
            Filter      = $Filter
            ErrorAction = "SilentlyContinue"
        }
    }
    process {
       
        if ($Recurse) {
            $gciParams['Recurse'] = $true
        }

        # 1. Filtramos por tamaño idéntico primero para evitar lecturas innecesarias
        Get-ChildItem @gciParams |
            Where-Object { $_.Length -gt 0 } | # Ignora archivos vacíos de 0 bytes
            Group-Object Length |
            Where-Object { $_.Count -gt 1 } |
            ForEach-Object {
                # 2. Calculamos el hash solo de los archivos candidatos
                $_.Group | Get-FileHash -Algorithm $Algorithm -ErrorAction SilentlyContinue
            } |
            Group-Object Hash |
            Where-Object { $_.Count -gt 1 } |
            ForEach-Object {
                [PSCustomObject]@{
                    Algorithm = $_.Group[0].Algorithm
                    Hash      = $_.Name
                    Count     = $_.Count
                    Size_MB   = [math]::Round((Get-Item -LiteralPath $_.Group[0].Path).Length / 1MB, 2)
                    Files     = ($_.Group.Path | ForEach-Object { Split-Path $_ -Leaf }) -join ", "
                    Paths     = $_.Group.Path
                }
            }
    }
}

function Invoke-StorageAudit {
    [CmdletBinding()]
    param (
        [Parameter(Mandatory)]
        [ValidateScript({ Test-Path -LiteralPath $_ -PathType Container })]
        [string]$Path,

        [int]$TopFolders = 10,

        [ValidateSet("Consola", "CSV", "HTML")]
        [string]$OutputFormat = "Consola",

        [string]$OutputDirectory = "."
    )

    Write-Host "`nIniciando auditoría en: $Path" -ForegroundColor Cyan

    # Ejecutar análisis
    Write-Host "1/2 Calculando las $TopFolders carpetas más pesadas..." -ForegroundColor Yellow
    $largestFolders = Get-LargestFolder -Path $Path -Number $TopFolders

    Write-Host "2/2 Buscando archivos duplicados (SHA256)..." -ForegroundColor Yellow
    $duplicateFiles = Get-DuplicateFile -Path $Path -Algorithm SHA256 -Recurse

    # Marca de tiempo para nombres de archivo únicos
    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"

    switch ($OutputFormat) {
        "Consola" {
            Write-Host "`n=== TOP $TopFolders CARPETAS MÁS PESADAS ===" -ForegroundColor Green
            if ($largestFolders) {
                $largestFolders | Format-Table Folder, Length_GB -AutoSize
            } else {
                Write-Host "No se encontraron subcarpetas."
            }

            Write-Host "=== ARCHIVOS DUPLICADOS DETECTADOS ===" -ForegroundColor Green
            if ($duplicateFiles) {
                $duplicateFiles | Format-Table Count, Size_MB, @{Label='Hash'; Expression={$_.Hash}; Width=18}, @{Label='Files'; Expression={$_.Files}; Width=45}
            } else {
                Write-Host "No se encontraron archivos duplicados."
            }
        }

        "CSV" {
            $csvFolders = Join-Path $OutputDirectory "Reporte_Carpetas_$timestamp.csv"
            $csvDuplicates = Join-Path $OutputDirectory "Reporte_Duplicados_$timestamp.csv"

            # Export-Csv requiere -Encoding UTF8 para conservar tildes y eñes en Excel
            $largestFolders | Export-Csv -Path $csvFolders -NoTypeInformation -Encoding UTF8
            $duplicateFiles | Export-Csv -Path $csvDuplicates -NoTypeInformation -Encoding UTF8

            Write-Host "`nReportes CSV generados exitosamente:" -ForegroundColor Green
            Write-Host " -> $csvFolders"
            Write-Host " -> $csvDuplicates"
        }

        "HTML" {
            $htmlReport = Join-Path $OutputDirectory "Auditoria_Almacenamiento_$timestamp.html"

            # Estilos CSS básicos para que el reporte HTML se vea limpio
            $css = @"
<style>
    body { font-family: Segoe UI, Arial, sans-serif; margin: 20px; background-color: #f9f9f9; }
    h1, h2 { color: #2c3e50; }
    table { border-collapse: collapse; width: 100%; margin-bottom: 25px; background: white; }
    th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
    th { background-color: #0078D4; color: white; }
    tr:nth-child(even) { background-color: #f2f2f2; }
</style>
"@
            $htmlFolders = $largestFolders | ConvertTo-Html -Fragment -PreContent "<h2>Top $TopFolders Carpetas Más Pesadas</h2>"
            $htmlDuplicates = $duplicateFiles | Select-Object Algorithm, Count, Size_MB, Files, Hash | ConvertTo-Html -Fragment -PreContent "<h2>Archivos Duplicados (SHA256)</h2>"

            $fullHtml = ConvertTo-Html -Head $css -Title "Auditoría de Disco" -Body "<h1>Reporte de Auditoría: $Path</h1><p>Fecha: $(Get-Date)</p>$htmlFolders$htmlDuplicates"
            $fullHtml | Out-File -FilePath $htmlReport -Encoding UTF8

            Write-Host "`nReporte HTML unificado generado en: $htmlReport" -ForegroundColor Green
        }
    }
}

