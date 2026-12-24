# 📊 PowerShell Storage & Duplicate File Auditor

Herramienta modular escrita en PowerShell para auditar el uso de almacenamiento en disco, identificar los directorios que consumen más espacio y detectar archivos duplicados mediante comparación de hashes criptográficos.

## 🚀 Características
* **Análisis de Directorios Pesados (`Get-LargestFolder`):** Calcula recursivamente el tamaño total en GB de las subcarpetas y ordena las más pesadas.
* **Detección Optimizada de Duplicados (`Get-DuplicateFile`):** Agrupa previamente los archivos por tamaño exacto en bytes (`Length`) antes de calcular el hash (`SHA256`, `SHA1` o `MD5`), reduciendo drásticamente las lecturas en disco.
* **Reportes Multi-formato (`Invoke-StorageAudit`):** Permite visualizar los resultados directamente en consola con formato tabular, exportar a archivos **CSV** compatibles con Excel o generar un reporte visual unificado en **HTML**.

## 📋 Requisitos
* Windows PowerShell 5.1 o PowerShell 7+

## 💻 Uso Rápido

1. Clona este repositorio e importa el módulo en tu sesión de PowerShell:
```powershell
git clone https://github.com
cd PowerShell-Storage-Auditor
Import-Module .\StorageAuditor.psm1
```

2. Ejecuta una auditoría mostrando los resultados en consola:
```powershell
Invoke-StorageAudit -Path "C:\Ruta\A\Auditar"
```

3. Exporta los resultados a **CSV** o **HTML**:
```powershell
# Exportar a CSV
Invoke-StorageAudit -Path "C:\Ruta\A\Auditar" -OutputFormat CSV -OutputDirectory ".\Reportes"

# Exportar a reporte visual HTML
Invoke-StorageAudit -Path "C:\Ruta\A\Auditar" -OutputFormat HTML
```
