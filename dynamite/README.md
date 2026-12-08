# Dynamite Desktop — Ambiente Linux Personalizado (Hyprland + Quickshell + Kitty + Zsh + Starship)

Implementação autoral inspirada na estética e arquitetura **Dynamite** (*saneAspect*), construída com foco em uso diário, baixo consumo em repouso, código modular e gerenciamento previsível via **dotfiles + symlinks relativos**.

---

## 1. Arquitetura do Projeto em `dotfiles/`

```text
dotfiles/
├── .gitignore                                    # Protege segredos, históricos, backups e caches
├── dynamite/
│   ├── README.md                                 # Documentação técnica, mapeamento e restauração
│   └── themes/                                   # Fonte única da verdade das 7 paletas do sistema
│       ├── index.json                            # Catálogo gerado automaticamente
│       ├── sapphire/                             # Escura profunda com destaque azul elétrico
│       ├── emerald/                              # Escura floresta com verde esmeralda
│       ├── obsidian/                             # Neutra escura minimalista
│       ├── tokyo_night/                          # Noturna clássica azul e violeta
│       ├── cyber_nord/                           # Escura profunda com ciano neon
│       ├── catppuccin_sapphire/                  # Catppuccin Mocha com safira e menta
│       └── nord/                                 # Ártica suave Frost e Aurora
├── hyprland/.config/hypr/
│   ├── hyprland.lua                              # Configuração principal Hyprland 0.57+ (Lua)
│   ├── keybinds.lua                              # Atalhos do sistema e da Ilha Dinâmica
│   ├── hyprlock.conf / hyprlock_init.conf        # Bloqueio de tela com autenticação PAM real
│   ├── hyprlock_background.conf                  # Lê wallpaper atual via symlink em ~/.local/state
│   ├── hypridle.conf                             # Gerenciamento de inatividade / DPMS
│   └── .luarc.json                               # Suporte LSP (lua_ls) para stubs do Hyprland
├── quickshell/.config/quickshell/
│   ├── shell.qml                                 # Ponto de entrada, janelas Wayland e IPC
│   ├── state/ShellState.qml                      # Máquina de estados explícita e OSD
│   ├── theme/ThemeService.qml                    # Tokens visuais reativos e preferências
│   ├── services/                                 # Serviços compartilhados (singletons)
│   │   ├── AudioService.qml                      # PipeWire / WirePlumber + seleção de saída
│   │   ├── BrightnessService.qml                 # Brilho via brightnessctl ou systemd-logind
│   │   ├── MediaService.qml                      # MPRIS2 (capa, progresso e controles)
│   │   ├── NetworkBluetoothService.qml           # NetworkManager (Wi-Fi), BlueZ e Luz Noturna
│   │   ├── PowerBatteryService.qml               # UPower, perfis de energia e sessão
│   │   ├── NotificationService.qml               # Servidor D-Bus org.freedesktop.Notifications
│   │   └── CatalogService.qml                    # Aplicativos (.desktop), temas e miniaturas
│   └── components/                               # Componentes visuais desacoplados
│       ├── DynamicIsland.qml                     # Cápsula/Notch com mola e relógio persistente
│       ├── ExpandedView.qml                      # Workspaces, player MPRIS e navegação rápida
│       ├── ControlCenterView.qml                 # Conectividade, sliders, histórico e energia
│       ├── LauncherRailView.qml                  # Trilho unificado: Apps | Temas | Wallpapers
│       ├── CalendarView.qml                      # Calendário mensal interativo
│       ├── SettingsView.qml                      # Painel de configurações da ilha e animações
│       ├── OsdOverlay.qml                        # Pílula temporária de volume/brilho
│       └── NotificationToasts.qml                # Alertas com temporizador pausado no hover
├── kitty/.config/kitty/kitty.conf                # Terminal com transparência, blur e Zsh
├── zshrc/.zshrc                                  # Zsh rápido com sugestões, menu e histórico
└── scripts/
    ├── install-dotfiles.sh                       # Instalador idempotente, validador e restaurador
    ├── dynamite-ctl                              # Controlador CLI seguro (sem concatenação shell)
    └── dynamite-session.sh                       # Inicializador limpo da sessão gráfica
```

### Separação entre Configuração Versionada e Estado Mutável
* **Configuração versionada:** Permanece exclusivamente em `~/dotfiles`.
* **Estado de execução e preferências mutáveis:** Fica em `~/.local/state/dynamite/` (`state.json`, `active-theme.json`, link `current_wallpaper`).
* **Miniaturas de wallpapers:** Geradas sob demanda em `~/.cache/dynamite/thumbs/`.
* **Backups automáticos:** Armazenados em `~/.local/state/dotfiles-backups/`.

---

## 2. Mapeamento Completo de Symlinks

| Destino no Sistema | Origem em `dotfiles/` (Link Relativo) | Observação |
| :--- | :--- | :--- |
| `~/.zshrc` | `dotfiles/zshrc/.zshrc` | Respeita `$ZDOTDIR` quando definido |
| `~/.config/quickshell` | `../dotfiles/quickshell/.config/quickshell` | Carregado automaticamente pelo `quickshell` |
| `~/.config/hypr/hyprland.lua` | `../../dotfiles/hyprland/.config/hypr/hyprland.lua` | Hyprland `0.57+` Lua |
| `~/.config/hypr/keybinds.lua` | `../../dotfiles/hyprland/.config/hypr/keybinds.lua` | Atalhos modulares |
| `~/.config/hypr/theme.lua` | `../../dotfiles/dynamite/themes/<tema>/hypr-theme.lua` | Atualizado ao trocar de tema |
| `~/.config/hypr/theme.conf` | `../../dotfiles/dynamite/themes/<tema>/hyprlock-theme.conf` | Variáveis de cor para o `hyprlock` |
| `~/.config/hypr/hyprlock.conf` | `../../dotfiles/hyprland/.config/hypr/hyprlock.conf` | Tela de bloqueio PAM |
| `~/.config/hypr/hyprlock_init.conf` | `../../dotfiles/hyprland/.config/hypr/hyprlock_init.conf` | Inicialização do `hyprlock` |
| `~/.config/hypr/hyprlock_background.conf` | `../../dotfiles/hyprland/.config/hypr/hyprlock_background.conf` | Aponta para `current_wallpaper` |
| `~/.config/hypr/hypridle.conf` | `../../dotfiles/hyprland/.config/hypr/hypridle.conf` | Inatividade / DPMS |
| `~/.config/hypr/.luarc.json` | `../../dotfiles/hyprland/.config/hypr/.luarc.json` | Autocomplete Lua |
| `~/.config/kitty/kitty.conf` | `../../dotfiles/kitty/.config/kitty/kitty.conf` | Configuração base do Kitty |
| `~/.config/kitty/theme.conf` | `../../dotfiles/dynamite/themes/<tema>/kitty-theme.conf` | Paleta ativa do Kitty |
| `~/.config/starship.toml` | `../dotfiles/dynamite/themes/<tema>/starship.toml` | Prompt Starship do tema ativo |

> **Exceção documentada (GTK 3 / GTK 4):** Ferramentas como `nwg-look` sobrescrevem diretamente `~/.config/gtk-3.0/settings.ini` e `~/.config/gtk-4.0/settings.ini` quebrando symlinks. Por isso, `dynamite-ctl` atualiza as chaves `[Settings]` desses arquivos preservando chaves existentes a partir da definição em `theme.json`.

---

## 3. Dependências e Instalação

### Pacotes Recomendados no Arch Linux
```bash
sudo pacman -S --needed \
  hyprland hyprlock hypridle hyprsunset \
  quickshell qt6-declarative qt6-wayland qt6-svg qt6-shadertools qt6-5compat \
  kitty zsh zsh-autosuggestions zsh-syntax-highlighting starship \
  pipewire wireplumber playerctl networkmanager bluez bluez-utils upower brightnessctl \
  awww wl-clipboard cliphist inter-font ttf-jetbrains-mono-nerd ffmpeg
```

*(Opcional para definir Zsh também como login shell no `/etc/passwd`: `chsh -s /usr/bin/zsh`. O Kitty e o Hyprland já iniciam Zsh automaticamente.)*

### Aplicar e Verificar Symlinks (Idempotente)
```bash
~/dotfiles/scripts/install-dotfiles.sh --apply
~/dotfiles/scripts/install-dotfiles.sh --verify
```

### Iniciar ou Reiniciar a Shell Gráfica
```bash
~/dotfiles/scripts/dynamite-session.sh --restart
```

---

## 4. Procedimento de Restauração Segura

Antes das alterações, o estado original completo foi salvo em:
`~/.local/state/dotfiles-backups/pre-dynamite-20261124`

Para restaurar integralmente o ambiente anterior (desativando Quickshell e reativando Waybar + Swaync + configs originais):
```bash
~/dotfiles/scripts/install-dotfiles.sh --restore ~/.local/state/dotfiles-backups/pre-dynamite-20261124
```

---

## 5. Atalhos Principais

| Atalho | Ação |
| :--- | :--- |
| `SUPER + Space` | Abre/fecha o **Launcher** na Ilha (`Apps` · `Tab` alterna `Temas` e `Wallpapers`) |
| `SUPER + I` | Expande ou recolhe a **Ilha Dinâmica** |
| `SUPER + N` | Abre/fecha a **Central de Controle e Notificações** |
| `SUPER + C` | Abre/fecha o **Calendário** |
| `SUPER + ,` | Abre/fecha as **Configurações da Ilha** (modo Notch/Cápsula, mola, monitor) |
| `SUPER + Shift + T` | Abre diretamente a aba **Temas** na Ilha |
| `SUPER + Shift + W` | Abre diretamente a aba **Wallpapers** na Ilha |
| `Escape` / Clique fora | Fecha submenus, limpa busca ou recolhe a Ilha |
| `SUPER + Enter` | Abre terminal **Kitty** com **Zsh + Starship** |
| `SUPER + Shift + L` | Bloqueia a sessão com autenticação PAM (`hyprlock`) |
| `XF86AudioRaise/Lower/Mute` | Ajusta volume PipeWire e exibe **OSD** |
| `XF86MonBrightnessUp/Down` | Ajusta brilho da tela e exibe **OSD** |

---

## 6. Guia Rápido de Personalização

1. **Criar um novo tema:** Copie `~/dotfiles/dynamite/themes/sapphire/` para `~/dotfiles/dynamite/themes/meu_tema/`, edite `theme.json` (cores semânticas, `defaultWallpaper`, fontes ou métricas) e execute:
   ```bash
   ~/dotfiles/scripts/dynamite-ctl sync-theme-files
   ~/dotfiles/scripts/dynamite-ctl theme apply meu_tema
   ```
2. **Adicionar wallpapers:** Coloque imagens `.png`, `.jpg` ou `.webp` em `~/dotfiles/wallpapers/`. As miniaturas PNG `480×270` são geradas automaticamente em `~/.cache/dynamite/thumbs/` e aparecem imediatamente na aba **Wallpapers** (`SUPER + Shift + W`), lembrando o último wallpaper usado em cada tema.
3. **Notificações & OSD integrados na Ilha:** Notificações enviadas via `notify-send "Título" "Mensagem"` expandem organicamente a própria pílula da Dynamic Island (com pausa automática no hover, botões de ação e histórico na Central `SUPER + N`), assim como ajustes de volume e brilho.
4. **Alternar formato da ilha, consultar estado ou ajustar mola via CLI/IPC:**
   ```bash
   qs ipc call island status
   qs ipc call island setMode floating   # pílula 100% redonda (ou: notch)
   ~/dotfiles/scripts/dynamite-ctl theme apply tokyo_night
   ~/dotfiles/scripts/dynamite-ctl settings set bounce 0.45
   ```
