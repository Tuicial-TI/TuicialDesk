# Tuicial Desk

Cliente de acesso remoto da Tuicial, baseado no [RustDesk](https://github.com/rustdesk/rustdesk) 1.5.3
(licença AGPL-3.0, ver `LICENCE`). Este repositório contém o código-fonte completo da versão modificada.

## O que foi alterado em relação ao RustDesk original

| Alteração | Onde |
|---|---|
| Nome do app `TuicialDesk` (pasta de config, serviço do Windows e URI próprios) | `tuicial/patch_hbb_common.py` (aplicado no CI em `libs/hbb_common/src/config.rs`) |
| Servidor `192.168.13.80` e chave pública embutidos | idem |
| Nome nos metadados do executável | `Cargo.toml`, `flutter/windows/runner/Runner.rc` |
| Ícones | `res/`, `flutter/windows/runner/resources/` |
| CI reduzido a Windows x64, sem MSI e sem assinatura | `.github/workflows/flutter-build.yml`, `.github/workflows/tuicial-build.yml` |

Por ter nome diferente de "RustDesk", o app desliga sozinho a checagem de atualização do RustDesk oficial
(`is_custom_client()` em `src/common.rs`) e convive com um RustDesk instalado no mesmo PC.

## Como compilar

GitHub → Actions → **Compilar Tuicial Desk (Windows x64)** → *Run workflow*.
Leva cerca de 1 hora. O instalador `TuicialDesk-<versão>-x86_64.exe` sai na aba **Releases**.

Instalação silenciosa num PC: `TuicialDesk-1.5.3-x86_64.exe --silent-install`
