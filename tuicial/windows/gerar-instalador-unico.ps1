# Gera o "Instalar-TuicialDesk.exe": UM arquivo que instala e configura tudo num PC
# (Tuicial Desk + senha da TI + acesso so por senha + atualizacao automatica + mostra o ID).
#
# Rode UMA vez (pelo GERAR-INSTALADOR.bat). Pede a senha da TI e grava o exe na area de trabalho.
# Gere de novo quando mudar a senha ou quando quiser trocar a versao embutida.
#
# ATENCAO: o exe gerado carrega a senha da TI dentro dele. Quem tiver o arquivo consegue extrair
# a senha. Guarde so com a TI (pen drive da TI) e nao deixe copias nos PCs dos usuarios.
# Ferramenta usada: IExpress, que ja vem no Windows.

param(
    [string]$Saida = (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Instalar-TuicialDesk.exe'),
    [switch]$Teste   # uso interno: gera com senha falsa, para testar o empacotamento
)
$ErrorActionPreference = 'Stop'

$Aqui      = $PSScriptRoot
$Instalar  = Join-Path $Aqui 'instalar-tuicialdesk.ps1'
$Atualizar = Join-Path $Aqui 'atualizar-tuicialdesk.ps1'
$conteudo  = Get-Content $Instalar -Raw
$nomeExe   = [regex]::Match($conteudo, "\`$Instalador\s*=\s*'([^']+)'").Groups[1].Value
$hashEsp   = [regex]::Match($conteudo, "\`$Sha256\s*=\s*'([0-9A-Fa-f]{64})'").Groups[1].Value
$versao    = [regex]::Match($conteudo, "\`$Versao\s*=\s*'([^']+)'").Groups[1].Value
$Setup     = Join-Path $Aqui $nomeExe

foreach ($f in $Instalar, $Atualizar, $Setup) { if (-not (Test-Path $f)) { throw "Falta o arquivo $f" } }
if ((Get-FileHash $Setup -Algorithm SHA256).Hash -ne $hashEsp) { throw "$nomeExe nao confere com o hash do instalar-tuicialdesk.ps1" }

Write-Host "== Gerar instalador unico do Tuicial Desk ($versao) ==" -ForegroundColor Cyan
if ($Teste) {
    $senha = 'senha-de-teste-123'
} else {
    function Read-Plain($msg) {
        $s = Read-Host $msg -AsSecureString
        [Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
    }
    do {
        $senha = Read-Plain 'Senha padrao da TI que vai dentro do instalador (minimo 8 caracteres)'
        $p2    = Read-Plain 'Repita a senha'
        $ok = ($senha -and $senha.Length -ge 8 -and $senha -ceq $p2)
        if (-not $ok) { Write-Host 'Senhas vazias, curtas ou diferentes. Tente de novo.' -ForegroundColor Yellow }
    } until ($ok)
    $p2 = $null
}

$stg = Join-Path $env:TEMP ('tuicial-gerar-' + [guid]::NewGuid().ToString('N'))
$out = Join-Path $stg 'saida'
New-Item -ItemType Directory -Force (Join-Path $stg 'pacote'), $out | Out-Null
try {
    $pac = Join-Path $stg 'pacote'
    Copy-Item $Instalar, $Atualizar, $Setup $pac
    [IO.File]::WriteAllText((Join-Path $pac 'senha-ti.dat'), [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($senha)))
    $senha = $null

    $alvo = Join-Path $out 'Instalar-TuicialDesk.exe'
    $sed = @"
[Version]
Class=IEXPRESS
SEDVersion=3
[Options]
PackagePurpose=InstallApp
ShowInstallProgramWindow=0
HideExtractAnimation=1
UseLongFileName=1
InsideCompressed=0
CAB_FixedSize=0
CAB_ResvCodeSigning=0
RebootMode=N
InstallPrompt=%InstallPrompt%
DisplayLicense=%DisplayLicense%
FinishMessage=%FinishMessage%
TargetName=%TargetName%
FriendlyName=%FriendlyName%
AppLaunched=%AppLaunched%
PostInstallCmd=%PostInstallCmd%
AdminQuietInstCmd=%AdminQuietInstCmd%
UserQuietInstCmd=%UserQuietInstCmd%
SourceFiles=SourceFiles
[Strings]
InstallPrompt=
DisplayLicense=
FinishMessage=
TargetName=$alvo
FriendlyName=Tuicial Desk
AppLaunched=powershell.exe -NoProfile -ExecutionPolicy Bypass -File instalar-tuicialdesk.ps1
PostInstallCmd=<None>
AdminQuietInstCmd=
UserQuietInstCmd=
FILE0="instalar-tuicialdesk.ps1"
FILE1="atualizar-tuicialdesk.ps1"
FILE2="$nomeExe"
FILE3="senha-ti.dat"
[SourceFiles]
SourceFiles0=$pac\
[SourceFiles0]
%FILE0%=
%FILE1%=
%FILE2%=
%FILE3%=
"@
    $sedArq = Join-Path $stg 'tuicial.sed'
    [IO.File]::WriteAllText($sedArq, $sed, [Text.Encoding]::Default)

    Write-Host 'Empacotando (leva uns segundos)...'
    $p = Start-Process "$env:WINDIR\System32\iexpress.exe" -ArgumentList '/N', '/Q', $sedArq -Wait -PassThru -WindowStyle Hidden
    if (-not (Test-Path $alvo)) { throw "O IExpress nao gerou o exe (codigo $($p.ExitCode))." }
    Move-Item $alvo $Saida -Force
}
finally {
    Remove-Item $stg -Recurse -Force -ErrorAction SilentlyContinue
}

$mb = [math]::Round((Get-Item $Saida).Length / 1MB, 1)
Write-Host ''
Write-Host "Pronto: $Saida ($mb MB, versao $versao)" -ForegroundColor Green
Write-Host 'Em cada PC: dois cliques nele, clicar "Sim" no aviso do Windows e anotar o ID que aparece no final.'
Write-Host 'Guarde esse exe so com a TI: ele contem a senha.' -ForegroundColor Yellow
