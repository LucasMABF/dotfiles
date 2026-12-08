# Manutenção, Snapshots Btrfs, Backups Restic e Diagnóstico (Etapa 12)

## 1. SSD / NVMe e Sistema de Arquivos Btrfs
- O volume raiz utiliza **Btrfs** com `compress=zstd:2`, `ssd` e `discard=async`.
- `fstrim.timer` pode ser habilitado adicionalmente para descarte periódico semanal:
  ```bash
  sudo systemctl enable --now fstrim.timer
  ```

## 2. Snapshots Btrfs Locais (`snapper`) vs. Backups Reais (`restic`)
> **Importante:** Snapshots Btrfs residem no mesmo disco físico e protegem contra atualizações ou edições acidentais, mas **não substituem backup externo** contra falha de hardware ou perda do equipamento.

- **Política recomendada para `snapper` (config `root`):**
  - `TIMELINE_CREATE="yes"` com retenção enxuta (`TIMELINE_LIMIT_HOURLY="5"`, `TIMELINE_LIMIT_DAILY="7"`, `TIMELINE_LIMIT_WEEKLY="2"`, `TIMELINE_LIMIT_MONTHLY="0"`, `TIMELINE_LIMIT_YEARLY="0"`) para não esgotar espaço em disco.
- **Backup criptografado e deduplicado com `restic`:**
  - Use `~/arch_dotfiles/scripts/restic-backup-verify.sh` para testar ou executar backups incrementais de `~/arch_dotfiles`, `~/.local/state/vaultwarden-backups` e `~/Documents` para disco externo ou destino remoto, com verificação real de restauração (`restic restore` + `diff`).

## 3. Limpeza Segura do Cache do Pacman (`paccache`)
- Mantenha as últimas 2 versões de cada pacote instalado para permitir downgrade rápido se necessário, removendo versões antigas:
  ```bash
  paccache -rk2
  paccache -ruk0
  sudo systemctl enable --now paccache.timer
  ```

## 4. Monitoramento de Saúde, Sensores e Recursos
- **SMART do SSD:** `sudo smartctl -H -A /dev/sda` (ou `/dev/nvme0n1`)
- **Temperaturas CPU/iGPU:** `sensors`
- **Processos, memória e I/O:** `btop`
- **Serviços systemd com falha:** `systemctl --failed` e `systemctl --user --failed`
