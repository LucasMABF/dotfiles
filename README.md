# arch_dotfiles — Arch Linux + Hyprland (Lua) + Quickshell ("Dynamite") + GNU Stow

Repositório reproduzível de dotfiles para Arch Linux gerenciado com **GNU Stow (`--no-folding`)**, preservando o desktop **Quickshell Dynamite**, **Hyprland 0.57+ (configuração Lua)**, **SDDM + UWSM**, modo **Always-On Homelab** (Sunshine/Moonlight, Tailscale, OpenClaw) e separação rigorosa entre configuração estática versionada e estado mutável em tempo de execução.

## Estrutura do Repositório

```text
arch_dotfiles/
├── README.md
├── .gitignore
├── manifests/
│   └── packages.txt          # Lista explícita dos pacotes Stow ativos
├── stow/                     # Pacotes GNU Stow (aplicados com --no-folding)
│   ├── hypr/                 # ~/.config/hypr/ (Lua) + ~/.config/uwsm/
│   ├── quickshell/           # ~/.config/quickshell/ (Dynamite Desktop Shell)
│   ├── kitty/                # ~/.config/kitty/
│   ├── rofi/                 # ~/.config/rofi/
│   ├── rofimoji/             # ~/.config/rofimoji.rc
│   ├── zsh/                  # ~/.zshrc
│   ├── fontconfig/           # ~/.config/fontconfig/
│   ├── xcompose/             # ~/.XCompose + ~/.config/XCompose
│   ├── fastfetch/            # ~/.config/fastfetch/
│   ├── nvim/                 # ~/.config/nvim/
│   ├── user-services/        # ~/.config/systemd/user/
│   ├── scripts/              # ~/.local/bin/ + ~/.local/share/applications/
│   └── cursor/               # ~/.local/share/icons/Bibata-Modern-Ice (XCursor + Hyprcursor)
├── scripts/
│   ├── bootstrap             # Preparação inicial não-destrutiva + Stow + auditoria
│   ├── stow-apply            # Simulação e aplicação explícita (--no-folding)
│   ├── stow-remove           # Remoção limpa de links simbólicos de pacotes
│   ├── audit-symlinks        # Auditoria estrita dos links simbólicos (exit != 0 em falha)
│   ├── validate              # Suíte completa: auditoria, ciclo em temp dir, idempotência e Hyprland
│   └── dynamite-ctl          # Controlador de paletas, wallpapers, áudio, rede e estado mutável
├── dynamite/themes/          # Definições base de paletas estáticas
├── assets/cursor/            # Fontes e scripts de build reproduzível do tema de cursor
├── services/vaultwarden/     # Template sanitizado Docker Compose para Vaultwarden
├── system/                   # Templates de arquivos /etc (instalados separadamente, fora do Stow)
├── docs/                     # Documentação complementar de arquitetura e manutenção
└── evidencias/               # Relatórios, logs, capturas e vídeos por etapa (indice.md)
```

## Separação entre Configuração Estática e Estado Mutável

Para evitar que trocas de paleta ou aplicativos sobrescrevam links simbólicos do GNU Stow:
- **Configuração estática (versionada em `stow/`):** `hypr/theme.lua`, `hypr/hyprlock.conf`, `kitty/kitty.conf`, `rofi/config.rasi` e `zsh/.zshrc` permanecem imutáveis e carregam os temas via `include` / `source` / `loadfile` / `STARSHIP_CONFIG`.
- **Estado mutável gerado em tempo de execução (fora do Git):** `~/.local/state/dynamite/current/` recebe atomicamente `hypr-theme.lua`, `hyprlock-theme.conf`, `kitty-theme.conf`, `rofi-theme.rasi` e `starship.toml` gerados por `scripts/dynamite-ctl`, além de `state.json`, `active-theme.json` e `current_wallpaper`.
- **Segredos e dados persistentes:** `.env`, certificados TLS, tokens, chaves privadas, históricos e volumes SQLite do Vaultwarden são ignorados no `.gitignore` e mantidos fora da árvore versionada.

## Operações com GNU Stow

> **Importante:** Sempre execute os comandos como o usuário dono dos dotfiles (`dan`), **nunca com `sudo`**. Não mova o diretório `/home/dan/arch_dotfiles` após aplicar os links sem remover/reaplicar e auditar os pacotes.

### 1. Simular e aplicar todos os pacotes ativos (ou um pacote específico)
```bash
# Simular todos os pacotes listados em manifests/packages.txt
~/arch_dotfiles/scripts/stow-apply --simulate

# Aplicar todos os pacotes ativos (simula automaticamente antes de aplicar)
~/arch_dotfiles/scripts/stow-apply

# Aplicar apenas um pacote específico (ex.: kitty)
~/arch_dotfiles/scripts/stow-apply kitty
```

### 2. Reaplicar pacotes quando necessário
```bash
# Reaplicar todos os pacotes ativos (--restow --no-folding)
~/arch_dotfiles/scripts/stow-apply --restow

# Reaplicar um único pacote após adicionar novos arquivos nele
~/arch_dotfiles/scripts/stow-apply --restow quickshell
```

### 3. Remover os links de um pacote com Stow
```bash
# Remover apenas os links de um pacote específico
~/arch_dotfiles/scripts/stow-remove fastfetch

# Simular remoção sem alterar o HOME
~/arch_dotfiles/scripts/stow-remove --simulate fastfetch
```

### 4. Auditar links simbólicos e validar integridade
```bash
# Executar auditoria estrita (retorna código != 0 em qualquer divergência)
~/arch_dotfiles/scripts/audit-symlinks

# Salvar relatório Markdown completo
~/arch_dotfiles/scripts/audit-symlinks --report ~/arch_dotfiles/evidencias/etapa-01/audit-symlinks-report.md

# Executar suíte completa (auditoria + teste em diretório temporário + idempotência + Hyprland)
~/arch_dotfiles/scripts/validate
```

### 5. Adicionar um novo pacote ao Stow
1. Crie a estrutura espelhando o `$HOME` dentro de `stow/<novo-pacote>/` (ex.: `stow/rofimoji/.config/rofimoji/rofimoji.rc`).
2. Se já existir arquivo regular no `$HOME`, faça backup fora do repositório (`~/.local/state/dotfiles-backups/`), compare o conteúdo, importe-o para `stow/<novo-pacote>/` e remova apenas o arquivo original já salvo.
3. Simule primeiro: `~/arch_dotfiles/scripts/stow-apply --simulate <novo-pacote>`.
4. Adicione `<novo-pacote>` em `manifests/packages.txt`.
5. Aplique e audite: `~/arch_dotfiles/scripts/stow-apply <novo-pacote> && ~/arch_dotfiles/scripts/audit-symlinks`.

### 6. Restaurar a configuração anterior (Rollback Pré-Stow)
Um backup integral pré-migração com manifesto SHA-256 encontra-se em:
`~/.local/state/dotfiles-backups/etapa-01-pre-stow/`
- `pre-stow-manifest.json`: hashes SHA-256, permissões e alvos originais de todos os itens migrados.
- `home_files/`: cópia fiel dos arquivos anteriores do `$HOME`.
- `dotfiles_repo_backup/`: snapshot completo do repositório anterior antes da reorganização para `arch_dotfiles`.

Para reverter:
```bash
# 1. Remover todos os links gerenciados pelo Stow
~/arch_dotfiles/scripts/stow-remove

# 2. Restaurar arquivos a partir de ~/.local/state/dotfiles-backups/etapa-01-pre-stow/home_files/
cp -a ~/.local/state/dotfiles-backups/etapa-01-pre-stow/home_files/. ~/
```
