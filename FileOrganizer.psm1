function Get-FileCategory {
    [OutputType([string])]
    param ([string]$Extension)

    switch ($Extension) {
        { $_ -in '.pdf', '.doc', '.docx', '.txt', '.xlsx', '.pptx', '.csv' } { 'Documentos' }
        { $_ -in '.jpg', '.jpeg', '.png', '.gif', '.webp', '.svg' }         { 'Imagenes' }
        { $_ -in '.exe', '.msi', '.msix', '.dmg' }                          { 'Instaladores' }
        { $_ -in '.zip', '.rar', '.7z', '.tar', '.gz' }                     { 'Comprimidos' }
        { $_ -in '.mp4', '.mkv', '.avi', '.mov', '.mp3', '.wav' }           { 'Multimedia' }
        default                                                             { 'Otros' }
    }
}


<#
.SYNOPSIS
    Organiza automáticamente los archivos sueltos de un directorio en subcarpetas por categoría.

.DESCRIPTION
    La función Start-OrderFileByExtension analiza los archivos en la ruta especificada (sin incluir subcarpetas),
    clasifica cada uno según su extensión mediante Get-FileCategory (Documentos, Imagenes, Instaladores,
    Comprimidos, Multimedia u Otros) y los mueve a su subcarpeta correspondiente.
    
    Incluye prevención de sobrescritura mediante marcas de tiempo, manejo de errores individual por archivo
    bloqueado y soporte para simulación previa con -DryRun o -WhatIf.

.PARAMETER Path
    Ruta del directorio que contiene los archivos a organizar. Acepta entrada por pipeline y valida que
    la ruta exista y sea una carpeta.

.PARAMETER DryRun
    Activa el modo simulación (equivalente a -WhatIf). Muestra qué carpetas se crearían, qué archivos
    se moverían y genera un resumen proyectado sin modificar ningún archivo en disco.

.EXAMPLE
    Start-OrderFileByExtension -Path "C:\Users\CALEBREQUENA\Downloads" -DryRun
    
    Simula la organización de la carpeta Descargas y muestra el resumen proyectado por categoría sin mover archivos.

.EXAMPLE
    Start-OrderFileByExtension -Path "C:\Users\CALEBREQUENA\Downloads"
    
    Ejecuta la organización real de los archivos sueltos en la carpeta Descargas.

.EXAMPLE
    "C:\Temp\Carpeta1", "C:\Temp\Carpeta2" | Start-OrderFileByExtension
    
    Organiza múltiples directorios pasando las rutas a través del pipeline y muestra un resumen acumulado al final.

.NOTES
    Autor: Caleb Requena
    Proyecto: PowerShell-Projects
#>

function Start-OrderFileByExtension {
    [CmdletBinding(SupportsShouldProcess=$True)]
    param (
        
        # Parameter help description
        [Parameter(Mandatory, ValueFromPipeline=$True)]

        #ES MEJOR ESTA VALIDACION QUE INSERTARLA EN EL BLOQUE PROCESS
        [ValidateScript({
            if (-not (Test-Path -LiteralPath $_ -PathType Container)) {
                throw "La ruta '$_' no existe o no es una carpeta válida."
            }
            return $true
        })]
        [string]$Path,

        [switch]$DryRun
    )
    
    begin{
        if($DryRun){
            $WhatIfPreference = $true
        }
        $summary = @{}
        $errores = 0
    }#BEGIN

    process{

        Get-ChildItem -LiteralPath $Path -file | ForEach-Object {

            $archivoActual = $_

            try {
                $category = Get-FileCategory -Extension $archivoActual.Extension
                $targetFolder = Join-Path -Path $Path -ChildPath $category 
                $destFile = Join-Path -Path $targetFolder -ChildPath $archivoActual.Name

                # 1. EVITAMOS LA COLISION SI EXISTE UN ARCHIVO SIN EXTENSION CON EL MISMO NOMBRE QUE EL TARGETFOLDER
                if (Test-Path -LiteralPath $targetFolder -PathType Leaf) {
                    throw "Existe un archivo llamado '$category' que impide crear la carpeta destino."
                }

                # 2. CREAMOS LA CARPETA SI NO EXISTE, Y VALIDANDO QUE SEA UNA CARPETA ( -PathType Container)
                if (-not (Test-Path -LiteralPath $targetFolder -PathType Container)) {
                    if ($PSCmdlet.ShouldProcess($targetFolder, "Crear Carpeta")) {
                        New-Item -Path $targetFolder -ItemType Directory -ErrorAction Stop | Out-Null
                    }
                }

                # 3. RENOMBRAMOS CON SUFIJO SI YA EXISTE UN FILE CON EL MISMO NOMBRE
                if (Test-Path -LiteralPath $destFile) {
                    $baseName = $archivoActual.BaseName
                    $timeStamp = Get-Date -Format "yyyy_MM_dd_HHmmss"
                    $destFile = Join-Path -Path $targetFolder -ChildPath "${baseName}_${timeStamp}$($archivoActual.Extension)"
                }
                
                # 4. MOVEMOS EL ARCHIVO
                if ($PSCmdlet.ShouldProcess($archivoActual.Name, "Mover a $category")) {
                    Move-Item -LiteralPath $archivoActual.FullName -Destination $destFile -ErrorAction Stop
                    $summary[$category]++
                }
                elseif ($WhatIfPreference) {
                    $summary[$category]++
                }
            }
            catch {
                Write-Warning "No se pudo mover '$($archivoActual.Name)': $($_.Exception.Message)"
                $errores++
            }            
        }

    }#PROCESS

    end{
        Write-Host "FINALIZÓ LA EJECUCIÓN" -ForegroundColor Cyan
        # Generamos la tabla resumen al finalizar todas las rutas del pipeline
        if ($summary.Count -gt 0) {
            $titulo = if ($WhatIfPreference) { "RESUMEN PROYECTADO (SIMULACIÓN)" } else { "RESUMEN DE ARCHIVOS MOVIDOS" }
            Write-Host "=== $titulo ===" -ForegroundColor Cyan

            $summary.GetEnumerator() | ForEach-Object {
                [PSCustomObject]@{
                    Categoria = $_.Key
                    Cantidad  = $_.Value
                }
            } | Sort-Object -Property Cantidad -Descending
        }
        else {
            Write-Host "No se encontraron archivos sueltos para organizar." -ForegroundColor Yellow
        }

        if ($errores -gt 0) {
            Write-Host "Archivos omitidos por error o bloqueo: $errores" -ForegroundColor Red
        }
    }#END

}#FUNCTION
