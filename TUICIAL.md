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

## Mudanças no programa

- `src/common.rs` → `using_public_server()` sempre `false` (o servidor da gráfica é embutido;
  tira o aviso falso "configure seu próprio servidor").
- `flutter/lib/tuicial/atualizacao.dart` → botão **Verificar atualizações** no painel esquerdo
  (só no programa instalado no Windows). Consulta a release Latest, compara com `versao.txt` e
  dispara a tarefa `TuicialDesk - Atualizar` (`schtasks /run`). O instalador libera usuário comum
  para disparar essa tarefa (não para alterá-la).

## Como lançar uma versão nova

1. GitHub → Actions → **Compilar Tuicial Desk (Windows x64)** → *Run workflow*, com uma tag nova
   (ex.: `tuicial-1.5.3-r4`). Leva de 40 min a 1h10.
2. O instalador sai na aba **Releases** como **pre-release**: os PCs ainda **não** pegam essa versão.
3. Teste a versão num PC (baixe o `.exe` da release e rode `--silent-install` por cima).
4. Aprovada: na release, desmarque *Set as a pre-release* e marque *Set as the latest release*.
   A partir daí cada PC se atualiza sozinho em até 1 dia.

Atalho: marque **publicar** no *Run workflow* para pular os passos 3 e 4. A release já sai como
Latest e cada PC pega na hora pelo botão **Verificar atualizações**, ou sozinho em até 1 dia.
Use só para mudanças pequenas e seguras: vai direto para todos os PCs.

Para voltar atrás, marque a release anterior como *latest* de novo (os PCs reinstalam ela).

## Instalação e atualização automática nos PCs

Scripts em `tuicial/windows/` (mesmo conteúdo do pacote entregue aos PCs):

- `instalar-tuicialdesk.bat` / `.ps1` — instala, define a senha padrão da TI (acesso só por senha
  permanente) e cria a tarefa agendada **TuicialDesk - Atualizar** (SYSTEM, 10 min após ligar o PC
  e todo dia ~12h15 com atraso aleatório de até 45 min).
- `atualizar-tuicialdesk.ps1` — consulta `releases/latest` deste repositório, compara com
  `C:\ProgramData\TuicialDeskersao.txt`, baixa o instalador, confere o SHA256 publicado pelo GitHub
  e instala por cima. Log em `C:\ProgramData\TuicialDesktualizar.log`.

Quem pode publicar uma release aqui pode instalar código em todos os PCs: mantenha a conta
`Tuicial-TI` com autenticação em dois fatores.
