# Instala o Tuicial Desk (cliente proprio, servidor e chave ja embutidos).
# Rode como Administrador (ou use o instalar-tuicialdesk.bat, que pede elevacao).
# Na MESMA pasta deste script precisam estar: TuicialDesk-1.5.3-x86_64.exe e atualizar-tuicialdesk.ps1
# Tambem instala a atualizacao automatica (tarefa agendada "TuicialDesk - Atualizar").
# Convive com um RustDesk ja instalado: nao mexe na configuracao dele.

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # esconde a barra azul do Test-NetConnection

# ---------- Configuracao ----------
$Instalador = 'TuicialDesk-1.5.3-x86_64.exe'
$Sha256     = 'F5703BA09FA2DABD8EE68108C4F7C9E7C995D26D060CC9D5E1CA5A2FD26E1A0C'
$Versao     = 'tuicial-1.5.3-r3'   # tag da release deste instalador
$PastaApp   = 'C:\Program Files\TuicialDesk'
$Base       = 'C:\ProgramData\TuicialDesk'
$Tarefa     = 'TuicialDesk - Atualizar'
$LogCsv     = 'C:\ProgramData\tuicialdesk-ids.csv'
# ----------------------------------

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) { Write-Host 'ERRO: rode como Administrador (use o instalar-tuicialdesk.bat).' -ForegroundColor Red; exit 1 }

# 1. Servidor acessivel?
Write-Host '== Testando servidor 192.168.13.80 ==' -ForegroundColor Cyan
foreach ($p in 21116, 21117) {
    if (-not (Test-NetConnection 192.168.13.80 -Port $p -WarningAction SilentlyContinue).TcpTestSucceeded) {
        Write-Host "ERRO: porta $p do servidor nao responde. Verifique a rede antes de continuar." -ForegroundColor Red; exit 1
    }
}
Write-Host 'Servidor OK.'

# 2. Instalar (se ainda nao existir)
function Find-AppExe { Get-Item (Join-Path $PastaApp 'TuicialDesk.exe') -ErrorAction SilentlyContinue }

$Atualizador = Join-Path $PSScriptRoot 'atualizar-tuicialdesk.ps1'
if (-not (Test-Path $Atualizador)) { Write-Host 'ERRO: nao achei atualizar-tuicialdesk.ps1 nesta pasta.' -ForegroundColor Red; exit 1 }

$instalouAgora = $false
if (-not (Find-AppExe)) {
    $setup = Join-Path $PSScriptRoot $Instalador
    if (-not (Test-Path $setup)) { Write-Host "ERRO: nao achei $Instalador nesta pasta." -ForegroundColor Red; exit 1 }
    if ((Get-FileHash $setup -Algorithm SHA256).Hash -ne $Sha256) {
        Write-Host 'ERRO: o instalador nao confere com o hash da release. Instalacao cancelada.' -ForegroundColor Red; exit 1
    }
    Write-Host '== Instalando Tuicial Desk ==' -ForegroundColor Cyan
    # Sem -Wait: o instalador deixa o app rodando e o -Wait travaria.
    Start-Process -FilePath $setup -ArgumentList '--silent-install'
    for ($i = 0; $i -lt 90 -and -not (Find-AppExe); $i++) { Start-Sleep -Seconds 2 }
    if (-not (Find-AppExe)) { Write-Host "ERRO: a instalacao nao terminou (nada em $PastaApp)." -ForegroundColor Red; exit 1 }
    Start-Sleep -Seconds 15
    $instalouAgora = $true
} else {
    Write-Host 'Tuicial Desk ja instalado.'
}
$Exe = (Find-AppExe).FullName

# 3. Senha padrao da TI (obrigatoria) e acesso so por senha permanente
function Read-Plain($msg) {
    $s = Read-Host $msg -AsSecureString
    [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
}
do {
    $p1 = Read-Plain 'Senha padrao da TI (minimo 8 caracteres)'
    $p2 = Read-Plain 'Repita a senha'
    $ok = ($p1 -and $p1.Length -ge 8 -and $p1 -ceq $p2)
    if (-not $ok) { Write-Host 'Senhas vazias, curtas ou diferentes. Tente de novo.' -ForegroundColor Yellow }
} until ($ok)
$r = (& $Exe --password $p1 | Out-String).Trim()
$p1 = $null; $p2 = $null
if ($r -notmatch 'Done') { Write-Host "ERRO ao definir a senha: $r" -ForegroundColor Red; exit 1 }
Write-Host 'Senha definida.'

# So senha permanente (some a senha temporaria da tela) e sem aceitar por clique
& $Exe --option verification-method use-permanent-password | Out-Null
& $Exe --option approve-mode password | Out-Null
Start-Sleep -Seconds 2
$vm = (& $Exe --option verification-method | Out-String).Trim()
$am = (& $Exe --option approve-mode | Out-String).Trim()
if ($vm -ne 'use-permanent-password' -or $am -ne 'password') {
    Write-Host "AVISO: opcoes nao confirmadas (verification-method='$vm', approve-mode='$am')." -ForegroundColor Yellow
} else {
    Write-Host 'Acesso configurado: somente senha permanente.'
}

# 4. Atualizacao automatica
Write-Host '== Configurando atualizacao automatica ==' -ForegroundColor Cyan
New-Item -ItemType Directory -Force $Base | Out-Null
# So SYSTEM e Administradores escrevem aqui (o atualizador roda como SYSTEM e executa o que baixa nesta pasta)
& icacls $Base /inheritance:r /grant:r '*S-1-5-18:(OI)(CI)F' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-32-545:(OI)(CI)RX' /T /C /Q | Out-Null
& icacls $Base /setowner '*S-1-5-32-544' /T /C /Q | Out-Null
Copy-Item $Atualizador (Join-Path $Base 'atualizar-tuicialdesk.ps1') -Force
$VersaoArq = Join-Path $Base 'versao.txt'
# Nao rebaixa a versao registrada se o PC ja foi atualizado depois deste pacote
if ($instalouAgora -or -not (Test-Path $VersaoArq)) { Set-Content -Path $VersaoArq -Value $Versao -Encoding ascii }

$acao  = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Base\atualizar-tuicialdesk.ps1`""
$diario = New-ScheduledTaskTrigger -Daily -At '12:15'
$diario.RandomDelay = 'PT45M'      # espalha os PCs para nao baterem no GitHub ao mesmo tempo
$boot  = New-ScheduledTaskTrigger -AtStartup
$boot.Delay = 'PT10M'
$quem  = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
$conf  = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 30) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName $Tarefa -Action $acao -Trigger $diario, $boot -Principal $quem -Settings $conf -Description 'Atualiza o Tuicial Desk a partir das releases de github.com/Tuicial-TI/TuicialDesk' -Force | Out-Null
# Usuario comum pode DISPARAR a tarefa (botao "Verificar atualizacoes" do app), mas nao alterar.
# Disparar so adianta o que a tarefa ja faz sozinha: baixa a versao Latest e confere o SHA256.
try {
    $agenda = New-Object -ComObject 'Schedule.Service'; $agenda.Connect()
    $t = $agenda.GetFolder('\').GetTask($Tarefa)
    $t.SetSecurityDescriptor('D:(A;;FA;;;SY)(A;;FA;;;BA)(A;;GRGX;;;AU)', 0)
    if ($t.GetSecurityDescriptor(4) -notmatch ';;;AU\)') { throw 'permissao nao aplicada' }
} catch {
    Write-Host "AVISO: o botao 'Verificar atualizacoes' pode nao funcionar para usuario comum ($($_.Exception.Message)). A atualizacao automatica continua valendo." -ForegroundColor Yellow
}
Write-Host "Tarefa '$Tarefa' criada (ao ligar o PC + todo dia ~12h). Versao registrada: $((Get-Content $VersaoArq -Raw).Trim())"

# 5. Mostrar e registrar o ID
$id = (& $Exe --get-id | Out-String).Trim()
Write-Host ''
Write-Host "PC: $env:COMPUTERNAME   ID Tuicial Desk: $id" -ForegroundColor Green
if (-not (Test-Path $LogCsv)) { 'data;pc;id' | Out-File $LogCsv -Encoding utf8 }
"$(Get-Date -Format 'yyyy-MM-dd HH:mm');$env:COMPUTERNAME;$id" | Out-File $LogCsv -Append -Encoding utf8
Write-Host "Anote esse ID no sistema de chamados. (Registro local: $LogCsv)"
