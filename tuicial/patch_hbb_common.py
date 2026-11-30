"""Aplica a identidade do Tuicial Desk no submodulo libs/hbb_common.

Roda no CI depois do checkout (o submodulo vem do repositorio oficial do RustDesk,
por isso a alteracao e feita na hora da compilacao em vez de commitada).
"""
import pathlib
import sys

APP_NAME = "TuicialDesk"          # sem espaco: o nome vira esquema de URI (tuicialdesk://)
SERVER = "192.168.13.80"
PUB_KEY = "WuGOkSRvVPkKyiQ3GKHiegeIoPFoMriv8WVWgsVBgA4="

cfg = pathlib.Path(__file__).resolve().parent.parent / "libs/hbb_common/src/config.rs"
src = cfg.read_text(encoding="utf-8")

troca = [
    ('RwLock::new("RustDesk".to_owned());', f'RwLock::new("{APP_NAME}".to_owned());'),
    ('pub const RENDEZVOUS_SERVERS: &[&str] = &["rs-ny.rustdesk.com"];',
     f'pub const RENDEZVOUS_SERVERS: &[&str] = &["{SERVER}"];'),
    ('pub const RS_PUB_KEY: &str = "OeVuKk5nlHiXp+APNn0Y3pC1Iwpwn44JGqrQCsWqmBw=";',
     f'pub const RS_PUB_KEY: &str = "{PUB_KEY}";'),
]
for antigo, novo in troca:
    n = src.count(antigo)
    if n != 1:
        sys.exit(f"ERRO: esperava 1 ocorrencia de {antigo!r} em config.rs, achei {n}")
    src = src.replace(antigo, novo)

cfg.write_text(src, encoding="utf-8")
print(f"config.rs: APP_NAME={APP_NAME}, servidor={SERVER}, chave aplicada")
