<#
.SYNOPSIS
    Manutenção Preventiva e Diagnóstico de Estações Windows - Versão 1.2

.DESCRIPTION
    Script voltado para suporte técnico e administração de sistemas Windows.
    Realiza inventário básico de hardware, diagnóstico de bateria, uptime, espaço em disco,
    saúde física dos discos (S.M.A.R.T.), verificação de reinicialização pendente, teste real
    de DNS, limpeza segura de temporários, reinício do Spooler e análise de consumo de RAM.
    Gera log completo via Start-Transcript e exibe resumo com alertas acionáveis.
    Requer privilégios de Administrador.

.NOTES
    Autor: Victor Alcantara
    Versão: 1.2
    Requisitos: Windows 10/11 | PowerShell 5.1+ | Execução como Administrador
#>

# 1. Trava de Segurança: Verifica se o script está sendo executado como Administrador
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

if (-not $isAdmin) {
    Write-Host "[ERRO] Este script requer privilégios de Administrador para ser executado." -ForegroundColor Red
    Read-Host "Pressione Enter para sair"
    exit 1
}

# 2. Inicia a gravação do log na pasta Documentos (compatível com redirecionamento OneDrive)
$docsPath = [Environment]::GetFolderPath('MyDocuments')
if (-not (Test-Path -Path $docsPath)) {
    $docsPath = $env:TEMP
}
$logFile = Join-Path -Path $docsPath -ChildPath "Manutencao_Preventiva_Log_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"
Start-Transcript -Path $logFile -Append | Out-Null

Write-Host "==========================================================" -ForegroundColor DarkCyan
Write-Host "        INICIANDO MANUTENÇÃO PREVENTIVA E DIAGNÓSTICO     " -ForegroundColor Green
Write-Host "==========================================================" -ForegroundColor DarkCyan

# 3. Inventário de hardware básico e identificação do usuário
$hw   = Get-CimInstance -ClassName Win32_ComputerSystem
$bios = Get-CimInstance -ClassName Win32_BIOS
$cpu  = (Get-CimInstance -ClassName Win32_Processor | Select-Object -First 1).Name.Trim()
$ram  = [math]::Round((Get-CimInstance -ClassName Win32_PhysicalMemory | Measure-Object -Property Capacity -Sum).Sum / 1GB, 2)
$user = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name

Write-Host "`n--- INVENTÁRIO E SISTEMA ---" -ForegroundColor Yellow
Write-Host "Usuário: " -ForegroundColor Gray -NoNewline; Write-Host "$user" -ForegroundColor White
Write-Host "Hostname: " -ForegroundColor Gray -NoNewline; Write-Host "$($hw.Name)" -ForegroundColor White
Write-Host "Equipamento: " -ForegroundColor Gray -NoNewline; Write-Host "$($hw.Model) | S/N: $($bios.SerialNumber)" -ForegroundColor Cyan
Write-Host "CPU/RAM: " -ForegroundColor Gray -NoNewline; Write-Host "$cpu | $ram GB" -ForegroundColor Cyan

# 4. Saúde da Bateria (apenas para notebooks)
$battery = Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
if ($battery) {
    $statusDescription = switch ($battery.BatteryStatus) {
        1 { "Outro / Descarregando" }
        2 { "Conectado à energia" }
        3 { "Carga Total" }
        6 { "Carregando" }
        default { "Verificar ($($battery.BatteryStatus))" }
    }
    Write-Host "Status da Bateria: " -ForegroundColor Gray -NoNewline
    Write-Host "$statusDescription | Carga: $($battery.EstimatedChargeRemaining)%" -ForegroundColor Yellow
}

# 5. Uptime do sistema
$os = Get-CimInstance -ClassName Win32_OperatingSystem
$uptime = (Get-Date) - $os.LastBootUpTime
Write-Host "Uptime do sistema: " -ForegroundColor Gray -NoNewline
Write-Host "$($uptime.Days) dias, $($uptime.Hours) horas, $($uptime.Minutes) minutos" -ForegroundColor Cyan

# 6. Espaço livre na unidade C:
$freeSpaceGB = $null
try {
    $volume = Get-Volume -DriveLetter C -ErrorAction Stop
    $freeSpaceGB = [math]::Round($volume.SizeRemaining / 1GB, 2)
    Write-Host "Espaço livre no C:: " -ForegroundColor Gray -NoNewline
    Write-Host "$freeSpaceGB GB" -ForegroundColor Cyan
} catch {
    Write-Warning "Não foi possível ler o espaço em disco automaticamente."
}

# 6.1 Diagnóstico de Saúde Física dos Discos (S.M.A.R.T.)
$discoComFalha = $false
try {
    $physicalDisks = Get-PhysicalDisk -ErrorAction Stop | Select-Object DeviceID, FriendlyName, MediaType, HealthStatus
    Write-Host "`nStatus de Saúde dos Discos Físicos:" -ForegroundColor Green
    foreach ($disk in $physicalDisks) {
        $isHealthy = ($disk.HealthStatus -eq "Healthy")
        if (-not $isHealthy) { $discoComFalha = $true }
        $color = if ($isHealthy) { "Green" } else { "Red" }
        Write-Host " - ID $($disk.DeviceID): " -ForegroundColor Gray -NoNewline
        Write-Host "$($disk.FriendlyName) | $($disk.MediaType) | Status: $($disk.HealthStatus)" -ForegroundColor $color
    }
} catch {
    Write-Warning "Não foi possível obter os dados de saúde física do disco."
}

# 7. Diagnóstico: Reinicialização Pendente (CBS e Windows Update)
$cbsReboot = Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending"
$wuReboot  = Test-Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired"
$rebootPending = ($cbsReboot -or $wuReboot)
Write-Host "`nReinicialização Pendente: " -ForegroundColor Gray -NoNewline
Write-Host "$(if ($rebootPending) { 'Sim' } else { 'Não' })" -ForegroundColor $(if ($rebootPending) { 'Yellow' } else { 'Cyan' })

# 8. Diagnóstico: Rede (IP Ativo e Resolução DNS Real)
$activeAdapters = (Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.Status -eq 'Up' }).InterfaceIndex
$ipAddress = "Não identificado"
if ($activeAdapters) {
    $ipObj = Get-NetIPAddress -AddressFamily IPv4 -InterfaceIndex $activeAdapters -ErrorAction SilentlyContinue |
             Where-Object { $_.IPAddress -notlike '169.254.*' -and $_.InterfaceAlias -notmatch 'Loopback' } |
             Select-Object -First 1
    if ($ipObj) { $ipAddress = $ipObj.IPAddress }
}

$dnsTest = $false
try {
    Resolve-DnsName -Name "google.com" -Type A -DnsOnly -ErrorAction Stop | Out-Null
    $dnsTest = $true
} catch {
    $dnsTest = $false
}

Write-Host "Endereço IP Local: " -ForegroundColor Gray -NoNewline
Write-Host "$ipAddress | DNS OK: $(if ($dnsTest) { 'Sim' } else { 'Não' })" -ForegroundColor Cyan

# 9. Limpeza segura de temporários, Lixeira e cache DNS (sem tocar no Prefetch)
Write-Host "`n--- AÇÕES DE MANUTENÇÃO ---" -ForegroundColor Yellow
$tempPaths = @(
    "C:\Windows\Temp\*",
    "$env:LOCALAPPDATA\Temp\*"
)

Write-Host "Limpando arquivos temporários e esvaziando a Lixeira..." -ForegroundColor Green
foreach ($path in $tempPaths) {
    if (Test-Path -Path (Split-Path -Path $path -Parent)) {
        Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
    }
}
Clear-RecycleBin -Force -ErrorAction SilentlyContinue

Write-Host "Limpando cache DNS (Flush DNS)..." -ForegroundColor Green
Clear-DnsClientCache -ErrorAction SilentlyContinue

# 10. Reinício do Spooler de Impressão
Write-Host "Reiniciando Spooler de Impressão..." -ForegroundColor Green
try {
    $spooler = Get-Service -Name Spooler -ErrorAction Stop
    if ($spooler.StartType -eq 'Disabled') {
        Write-Warning "Serviço Spooler está desabilitado nesta estação. Etapa ignorada."
    } else {
        Restart-Service -Name Spooler -Force -ErrorAction Stop
    }
} catch {
    Write-Warning "Não foi possível reiniciar o serviço Spooler: $($_.Exception.Message)"
}

# 11. Análise de gargalos de desempenho (Top 3 RAM)
Write-Host "`n--- TOP 3 PROCESSOS (MEMÓRIA RAM) ---" -ForegroundColor Yellow
Get-Process |
    Sort-Object -Property WS -Descending |
    Select-Object -First 3 -Property Name, @{Name="RAM (MB)"; Expression={[math]::Round($_.WS / 1MB, 2)}} |
    Format-Table -AutoSize

# 12. Resumo Final com Alertas Acionáveis
Write-Host "--- RESUMO FINAL ---" -ForegroundColor Green
$alertasDisparados = 0

if ($uptime.Days -ge 7) {
    Write-Host "[!] ALERTA: Uptime elevado ($($uptime.Days) dias). Recomenda-se reiniciar o sistema." -ForegroundColor Red
    $alertasDisparados++
}

if ($null -ne $freeSpaceGB -and $freeSpaceGB -lt 20) {
    Write-Host "[!] ALERTA: Espaço livre em C: abaixo de 20 GB ($freeSpaceGB GB disponíveis)." -ForegroundColor Red
    $alertasDisparados++
}

if ($discoComFalha) {
    Write-Host "[!] ALERTA CRÍTICO: Um ou mais discos físicos reportaram falha de integridade (S.M.A.R.T.)." -ForegroundColor Red
    $alertasDisparados++
}

if (-not $dnsTest) {
    Write-Host "[!] ALERTA: Falha na resolução DNS. Verifique a conectividade de rede." -ForegroundColor Red
    $alertasDisparados++
}

if ($rebootPending) {
    Write-Host "[!] ALERTA: Há uma reinicialização pendente do sistema/Windows Update." -ForegroundColor Red
    $alertasDisparados++
}

if ($alertasDisparados -eq 0) {
    Write-Host "[OK] Nenhum alerta crítico detectado. Estação operando dentro dos parâmetros esperados." -ForegroundColor Green
}

Write-Host "`nLog salvo em: $logFile" -ForegroundColor DarkGray
Write-Host "--- PROCESSO CONCLUÍDO ---" -ForegroundColor Green

Stop-Transcript | Out-Null
Read-Host "Pressione Enter para fechar esta janela"