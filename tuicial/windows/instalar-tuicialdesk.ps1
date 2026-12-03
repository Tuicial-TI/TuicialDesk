# Instala o Tuicial Desk (cliente proprio, servidor e chave ja embutidos).
# Normalmente roda de dentro do "Instalar-TuicialDesk.exe" (gerado pelo gerar-instalador-unico.ps1),
# que ja traz a senha da TI. Tambem funciona solto: pede elevacao e, sem senha-ti.dat, pergunta a senha.
# Na MESMA pasta precisam estar: TuicialDesk-1.5.3-x86_64.exe e atualizar-tuicialdesk.ps1
# Convive com um RustDesk ja instalado: nao mexe na configuracao dele.

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # esconde a barra azul do Test-NetConnection

# ---------- Configuracao ----------
$Instalador = 'TuicialDesk-1.5.3-x86_64.exe'
$Sha256     = 'D61D65B72116904BB1D9BB5FB1DE0A4FAA4061BA7F813B163048534F6C99F77B'
$Versao     = 'tuicial-1.5.3-r4'   # tag da release deste instalador
$PastaApp   = 'C:\Program Files\TuicialDesk'
$Base       = 'C:\ProgramData\TuicialDesk'
$Tarefa     = 'TuicialDesk - Atualizar'
$LogCsv     = 'C:\ProgramData\tuicialdesk-ids.csv'
# ----------------------------------

Add-Type -AssemblyName System.Windows.Forms
function Show-Msg($texto, $icone = 'Information') {
    [void][System.Windows.Forms.MessageBox]::Show($texto, 'Tuicial Desk', 'OK', $icone)
}
function Stop-Falha($texto) {
    Write-Host "ERRO: $texto" -ForegroundColor Red
    Show-Msg "Nao foi possivel instalar o Tuicial Desk.`n`n$texto" 'Error'
    exit 1
}

# 0. Administrador (pede pelo UAC se precisar e espera terminar)
$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    try {
        $p = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"")
        exit $p.ExitCode
    } catch {
        Stop-Falha 'E preciso permitir como administrador (clique "Sim" no aviso do Windows).'
    }
}

try {
    # 1. Servidor acessivel?
    Write-Host '== Testando servidor 192.168.13.80 ==' -ForegroundColor Cyan
    foreach ($porta in 21116, 21117) {
        if (-not (Test-NetConnection 192.168.13.80 -Port $porta -WarningAction SilentlyContinue).TcpTestSucceeded) {
            Stop-Falha "O servidor 192.168.13.80 (porta $porta) nao responde. Verifique a rede deste PC."
        }
    }
    Write-Host 'Servidor OK.'

    # Senha da TI: embutida pelo gerador (senha-ti.dat) ou perguntada
    $ArqSenha = Join-Path $PSScriptRoot 'senha-ti.dat'
    if (Test-Path $ArqSenha) {
        $Senha = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String((Get-Content $ArqSenha -Raw).Trim()))
    } else {
        function Read-Plain($msg) {
            $s = Read-Host $msg -AsSecureString
            [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
        }
        do {
            $Senha = Read-Plain 'Senha padrao da TI (minimo 8 caracteres)'
            $p2 = Read-Plain 'Repita a senha'
            $ok = ($Senha -and $Senha.Length -ge 8 -and $Senha -ceq $p2)
            if (-not $ok) { Write-Host 'Senhas vazias, curtas ou diferentes. Tente de novo.' -ForegroundColor Yellow }
        } until ($ok)
        $p2 = $null
    }
    if (-not $Senha -or $Senha.Length -lt 8) { Stop-Falha 'Senha da TI invalida no instalador. Gere o instalador de novo.' }

    # 2. Instalar (se ainda nao existir)
    function Find-AppExe { Get-Item (Join-Path $PastaApp 'TuicialDesk.exe') -ErrorAction SilentlyContinue }
    $Atualizador = Join-Path $PSScriptRoot 'atualizar-tuicialdesk.ps1'
    if (-not (Test-Path $Atualizador)) { Stop-Falha 'Arquivo atualizar-tuicialdesk.ps1 nao encontrado no pacote.' }

    $instalouAgora = $false
    if (-not (Find-AppExe)) {
        $setup = Join-Path $PSScriptRoot $Instalador
        if (-not (Test-Path $setup)) { Stop-Falha "Arquivo $Instalador nao encontrado no pacote." }
        if ((Get-FileHash $setup -Algorithm SHA256).Hash -ne $Sha256) {
            Stop-Falha 'O instalador esta corrompido (hash nao confere). Copie o Instalar-TuicialDesk.exe de novo.'
        }
        Write-Host '== Instalando Tuicial Desk ==' -ForegroundColor Cyan
        # Sem -Wait: o instalador deixa o app rodando e o -Wait travaria.
        Start-Process -FilePath $setup -ArgumentList '--silent-install'
        for ($i = 0; $i -lt 90 -and -not (Find-AppExe); $i++) { Start-Sleep -Seconds 2 }
        if (-not (Find-AppExe)) { Stop-Falha "A instalacao nao terminou (nada em $PastaApp)." }
        Start-Sleep -Seconds 15
        $instalouAgora = $true
    } else {
        Write-Host 'Tuicial Desk ja instalado.'
    }
    $Exe = (Find-AppExe).FullName

    # 3. Senha padrao da TI e acesso so por senha permanente
    $r = (& $Exe --password $Senha | Out-String).Trim()
    $Senha = $null
    if ($r -notmatch 'Done') { Stop-Falha "Erro ao definir a senha: $r" }
    Write-Host 'Senha definida.'

    # So senha permanente (some a senha temporaria da tela) e sem aceitar por clique
    & $Exe --option verification-method use-permanent-password | Out-Null
    & $Exe --option approve-mode password | Out-Null
    Start-Sleep -Seconds 2
    $vm = (& $Exe --option verification-method | Out-String).Trim()
    $am = (& $Exe --option approve-mode | Out-String).Trim()
    $avisos = @()
    if ($vm -ne 'use-permanent-password' -or $am -ne 'password') {
        $avisos += "Opcoes de acesso nao confirmadas (verification-method='$vm', approve-mode='$am')."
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

    $acao   = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File `"$Base\atualizar-tuicialdesk.ps1`""
    $diario = New-ScheduledTaskTrigger -Daily -At '12:15'
    $diario.RandomDelay = 'PT45M'      # espalha os PCs para nao baterem no GitHub ao mesmo tempo
    $boot   = New-ScheduledTaskTrigger -AtStartup
    $boot.Delay = 'PT10M'
    $quem   = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
    $conf   = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 30) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $Tarefa -Action $acao -Trigger $diario, $boot -Principal $quem -Settings $conf -Description 'Atualiza o Tuicial Desk a partir das releases de github.com/Tuicial-TI/TuicialDesk' -Force | Out-Null
    # Usuario comum pode DISPARAR a tarefa (botao "Verificar atualizacoes" do app), mas nao alterar.
    try {
        $agenda = New-Object -ComObject 'Schedule.Service'; $agenda.Connect()
        $t = $agenda.GetFolder('\').GetTask($Tarefa)
        $t.SetSecurityDescriptor('D:(A;;FA;;;SY)(A;;FA;;;BA)(A;;GRGX;;;AU)', 0)
        if ($t.GetSecurityDescriptor(4) -notmatch ';;;AU\)') { throw 'permissao nao aplicada' }
    } catch {
        $avisos += "O botao 'Verificar atualizacoes' pode nao funcionar para usuario comum ($($_.Exception.Message))."
    }
    Write-Host "Tarefa '$Tarefa' criada."

    # 5. Mostrar e registrar o ID
    $id = (& $Exe --get-id | Out-String).Trim()
    if (-not (Test-Path $LogCsv)) { 'data;pc;id' | Out-File $LogCsv -Encoding utf8 }
    "$(Get-Date -Format 'yyyy-MM-dd HH:mm');$env:COMPUTERNAME;$id" | Out-File $LogCsv -Append -Encoding utf8
    try { Set-Clipboard -Value $id } catch {}
    Write-Host "PC: $env:COMPUTERNAME   ID Tuicial Desk: $id" -ForegroundColor Green

    $texto = "Tuicial Desk instalado e configurado.`n`nPC: $env:COMPUTERNAME`nID: $id`n`n(O ID ja foi copiado. Anote no sistema de chamados.)"
    if ($avisos) { Show-Msg ($texto + "`n`nAVISOS:`n" + ($avisos -join "`n")) 'Warning' } else { Show-Msg $texto }
    exit 0
}
catch {
    Stop-Falha $_.Exception.Message
}
