# Atualizador automatico do Tuicial Desk.
# Roda como SYSTEM pela tarefa agendada "TuicialDesk - Atualizar" (criada pelo instalar-tuicialdesk.ps1),
# 10 min depois de ligar o PC e todo dia por volta do meio-dia.
#
# Como funciona:
#  1. Consulta a release marcada como "Latest" em github.com/Tuicial-TI/TuicialDesk
#     (pre-releases sao ignoradas: e assim que a TI testa uma versao antes de liberar).
#  2. Se a tag for diferente da instalada (C:\ProgramData\TuicialDesk\versao.txt),
#     baixa o instalador, confere o SHA256 publicado pelo GitHub e instala por cima
#     com --silent-install (senha e configuracoes sao mantidas).
#  3. Registra tudo em C:\ProgramData\TuicialDesk\atualizar.log
#
# Teste manual (como Administrador):  powershell -ExecutionPolicy Bypass -File atualizar-tuicialdesk.ps1 -SoVerificar

param([switch]$SoVerificar)

$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'

$Repo      = 'Tuicial-TI/TuicialDesk'
$Base      = 'C:\ProgramData\TuicialDesk'
$VersaoArq = Join-Path $Base 'versao.txt'
$LogArq    = Join-Path $Base 'atualizar.log'
$Exe       = 'C:\Program Files\TuicialDesk\TuicialDesk.exe'
$Servico   = 'TuicialDesk'

function Write-Log($msg) {
    $linha = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $msg"
    Write-Host $linha
    try {
        if ((Test-Path $LogArq) -and (Get-Item $LogArq).Length -gt 512KB) { Move-Item $LogArq "$LogArq.old" -Force }
        $linha | Out-File $LogArq -Append -Encoding utf8
    } catch {}
}

try {
    New-Item -ItemType Directory -Force $Base | Out-Null
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    $atual = if (Test-Path $VersaoArq) { (Get-Content $VersaoArq -Raw).Trim() } else { '' }
    # Sem programa e sem registro de versao = PC onde o Tuicial Desk nunca foi instalado (ou foi removido de proposito).
    if (-not (Test-Path $Exe) -and -not $atual) { Write-Log 'Tuicial Desk nao esta instalado; nada a fazer.'; exit 0 }

    $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -TimeoutSec 60 `
        -Headers @{ 'User-Agent' = 'TuicialDesk-Atualizador'; 'Accept' = 'application/vnd.github+json' }
    $tag = [string]$rel.tag_name

    if ($tag -eq $atual -and (Test-Path $Exe)) { Write-Log "Ja esta na versao mais recente ($tag)."; exit 0 }

    $asset = $rel.assets | Where-Object { $_.name -match '^TuicialDesk-[\w.\-]+\.exe$' } | Select-Object -First 1
    if (-not $asset) { throw "a release $tag nao tem instalador TuicialDesk-*.exe" }
    if ([string]$asset.digest -notmatch '^sha256:([0-9a-fA-F]{64})$') { throw "a release $tag nao informa o SHA256 do instalador" }
    $esperado = $Matches[1].ToUpper()
    $url = [string]$asset.browser_download_url
    if ($url -notlike "https://github.com/$Repo/releases/download/*") { throw "URL de download inesperada: $url" }

    Write-Log "Atualizacao disponivel: '$atual' -> '$tag'"
    if ($SoVerificar) { exit 0 }

    # Pasta de download limpa a cada vez (so SYSTEM/Administradores escrevem em $Base)
    $dl = Join-Path $Base 'download'
    if (Test-Path $dl) { Remove-Item $dl -Recurse -Force }
    New-Item -ItemType Directory -Force $dl | Out-Null
    $arq = Join-Path $dl $asset.name

    Invoke-WebRequest -Uri $url -OutFile $arq -UseBasicParsing -TimeoutSec 900
    $hash = (Get-FileHash $arq -Algorithm SHA256).Hash
    if ($hash -ne $esperado) { Remove-Item $arq -Force; throw "SHA256 nao confere (baixado $hash, esperado $esperado)" }
    Write-Log 'SHA256 conferido. Instalando por cima...'

    # Sem -Wait: o instalador deixa o app aberto e o -Wait esperaria para sempre.
    $p = Start-Process -FilePath $arq -ArgumentList '--silent-install' -PassThru
    [void]$p.WaitForExit(600000)

    # Espera o programa e o servico voltarem (ate ~3 min)
    $ok = $false
    for ($i = 0; $i -lt 36; $i++) {
        Start-Sleep -Seconds 5
        $svc = Get-Service -Name $Servico -ErrorAction SilentlyContinue
        if ((Test-Path $Exe) -and $svc -and $svc.Status -eq 'Running') { $ok = $true; break }
    }
    if (-not $ok) {
        $svc = Get-Service -Name $Servico -ErrorAction SilentlyContinue
        if ($svc -and (Test-Path $Exe)) { Start-Service $Servico -ErrorAction SilentlyContinue; Start-Sleep 5 }
        $svc = Get-Service -Name $Servico -ErrorAction SilentlyContinue
        if (-not ((Test-Path $Exe) -and $svc -and $svc.Status -eq 'Running')) {
            throw "depois de instalar, o programa ou o servico $Servico nao esta rodando (nova tentativa na proxima execucao)"
        }
    }

    Set-Content -Path $VersaoArq -Value $tag -Encoding ascii
    Remove-Item $dl -Recurse -Force -ErrorAction SilentlyContinue
    Write-Log "Atualizado para $tag."
    exit 0
}
catch {
    Write-Log "ERRO: $($_.Exception.Message)"
    exit 1
}
