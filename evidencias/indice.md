# Índice Geral de Evidências — `arch_dotfiles`

Registro estruturado de auditorias, logs, capturas de tela e vídeos de validação por etapa.

---

## Etapa 00 — Inventário e Matriz Inicial
- **Inventário sanitizado da máquina:** [inventario-sanitizado.txt](file:///home/dan/arch_dotfiles/evidencias/etapa-00/inventario-sanitizado.txt)
- **Captura inicial do desktop:** [desktop-inicial.png](file:///home/dan/arch_dotfiles/evidencias/etapa-00/desktop-inicial.png)
- **Backup baseline pré-alterações:** `/home/dan/.local/state/dotfiles-backups/etapa-00-baseline-20261208-000827/`

## Etapa 01 — Repositório Git, GNU Stow (`--no-folding`) e Auditoria de Links
- **Simulação detalhada do Stow (`--simulate --verbose`):** [stow-simulate.log](file:///home/dan/arch_dotfiles/evidencias/etapa-01/stow-simulate.log)
- **Aplicação real dos 11 pacotes ativos:** [stow-apply.log](file:///home/dan/arch_dotfiles/evidencias/etapa-01/stow-apply.log)
- **Relatório completo da auditoria de links simbólicos:** [audit-symlinks-report.md](file:///home/dan/arch_dotfiles/evidencias/etapa-01/audit-symlinks-report.md)
- **Log bruto da auditoria (`exit 0`):** [audit-symlinks.log](file:///home/dan/arch_dotfiles/evidencias/etapa-01/audit-symlinks.log)
- **Suíte de validação reproduzível (ciclo em diretório temporário, 2ª aplicação idempotente, troca de paleta, `hyprctl configerrors`, varredura de segredos):** [validate-suite.log](file:///home/dan/arch_dotfiles/evidencias/etapa-01/validate-suite.log)
- **Captura do desktop pós-migração para Stow:** [desktop-pos-stow.png](file:///home/dan/arch_dotfiles/evidencias/etapa-01/desktop-pos-stow.png)
- **Backup integral pré-Stow (SHA-256 + arquivos originais):** `/home/dan/.local/state/dotfiles-backups/etapa-01-pre-stow/pre-stow-manifest.json`
