# Índice Geral de Evidências — `arch_dotfiles`

Registro estruturado de auditorias, logs, capturas de tela e vídeos de validação por etapa.

---

## Etapa 00 — Inventário e Matriz Inicial
- **Inventário sanitizado da máquina:** [inventario-sanitizado.txt](file:///home/dan/arch_dotfiles/evidencias/etapa-00/inventario-sanitizado.txt)
- **Captura inicial do desktop:** [desktop-inicial.png](file:///home/dan/arch_dotfiles/evidencias/etapa-00/desktop-inicial.png)
- **Backup baseline pré-alterações:** `/home/dan/.local/state/dotfiles-backups/etapa-00-baseline-20261208-000827/`

## Etapa 01 — Repositório Git, GNU Stow (`--no-folding`) e Auditoria de Links
- **Simulação detalhada do Stow (`--simulate --verbose`):** [stow-simulate.log](file:///home/dan/arch_dotfiles/evidencias/etapa-01/stow-simulate.log)
- **Aplicação real dos pacotes ativos:** [stow-apply.log](file:///home/dan/arch_dotfiles/evidencias/etapa-01/stow-apply.log)
- **Relatório completo da auditoria de links simbólicos:** [audit-symlinks-report.md](file:///home/dan/arch_dotfiles/evidencias/etapa-01/audit-symlinks-report.md)
- **Suíte de validação reproduzível (ciclo em diretório temporário, 2ª aplicação idempotente, troca de paleta, `hyprctl configerrors`, varredura de segredos):** [validate-suite.log](file:///home/dan/arch_dotfiles/evidencias/etapa-01/validate-suite.log)
- **Captura do desktop pós-migração para Stow:** [desktop-pos-stow.png](file:///home/dan/arch_dotfiles/evidencias/etapa-01/desktop-pos-stow.png)

## Etapa 02 — Base Arch, Sessão Wayland, Portais XDG e GPU Intel HD 620
- **Diagnóstico de kernel, portais XDG, GPU `i915`/`iHD` e sessão Hyprland:** [sessao-portais-gpu.txt](file:///home/dan/arch_dotfiles/evidencias/etapa-02/sessao-portais-gpu.txt)

## Etapa 03 — Rede, Bluetooth e Áudio PipeWire/WirePlumber
- **Diagnóstico sanitizado de NetworkManager, BlueZ e PipeWire/WirePlumber:** [rede-bluetooth-audio.txt](file:///home/dan/arch_dotfiles/evidencias/etapa-03/rede-bluetooth-audio.txt)
- **Teste real de captura PCM 48 kHz do microfone (sem retenção de áudio):** [mic-capture-check.txt](file:///home/dan/arch_dotfiles/evidencias/etapa-03/mic-capture-check.txt)

## Etapa 04 — Lançador `.desktop` (`rofi -dmenu` sem `eval`) e MIME PDF
- **Saída validada do parser `.desktop` (`rofi-dmenu-apps --list-only`):** [rofi-dmenu-apps-parsed.txt](file:///home/dan/arch_dotfiles/evidencias/etapa-04/rofi-dmenu-apps-parsed.txt)

## Etapa 05 — Área de Transferência com Filtro de Segredos e Emoji Picker (`SUPER + .`)
- **Teste automatizado do filtro anti-segredos do `cliphist`:** [clipboard-secret-filter-test.txt](file:///home/dan/arch_dotfiles/evidencias/etapa-05/clipboard-secret-filter-test.txt)

## Etapa 07 — Ajuste de Proporção do Cursor (`Bibata-Modern-Ice` Setinha vs. Mãozinha Luva Branca)
- **Comparativo visual Antes vs. Depois (bucket 40px para `19px @ scale 2` + hotspots):** [cursor-proporcao-antes-depois.png](file:///home/dan/arch_dotfiles/evidencias/etapa-07/cursor-proporcao-antes-depois.png)
- **Métricas completas dos 14 tamanhos XCursor + 56 formas Hyprcursor `.hlc`:** [cursor-metrics.txt](file:///home/dan/arch_dotfiles/evidencias/etapa-07/cursor-metrics.txt)
- **Relatório de auditoria Stow com 286/286 links e aliases internos do cursor:** [audit-symlinks-cursor.md](file:///home/dan/arch_dotfiles/evidencias/etapa-07/audit-symlinks-cursor.md)
