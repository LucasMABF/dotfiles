# Integração entre Dispositivos (iPhone, iPad, macOS, Windows) e Vaultwarden

## 1. Mapa de Dispositivos na Rede / Tailnet
- **Arch Linux (`archlinux`) — Always-On Homelab & Desktop Principal:** `100.126.186.32`
- **macOS:** `100.69.71.3`
- **Windows:** `100.127.207.76`
- **iPhone e iPad:** Conectados na mesma Wi-Fi local e/ou Tailscale iOS/iPadOS

---

## 2. Integração com iPhone, iPad, macOS e Windows (Etapa 10)

### 2.1. KDE Connect (sem instalar Plasma Desktop)
- **Uso no Hyprland:** `kdeconnectd` roda de forma leve em segundo plano; controle via `kdeconnect-cli` ou `kdeconnect-app`.
- **Portas necessárias (LAN):** `1714:1764` TCP e UDP na rede local confiável.
- **O que funciona no iPhone / iPad (Limitações reais do iOS):**
  - **Funciona:** Pareamento TLS na mesma Wi-Fi, envio/recebimento de arquivos, envio manual de área de transferência a partir do app KDE Connect aberto, controle de mídia (`MPRIS` / Spotify), mouse/apresentação remota e comando `ping`.
  - **Limitações impostas pelo iOS/iPadOS:** O iOS suspende processos em segundo plano após alguns minutos quando a tela do iPhone bloqueia ou o app sai de foco; **não há** leitura/envio de SMS pelo KDE Connect no iOS, espelhamento completo de notificações bidirecional como no Android nem captura automática contínua do clipboard do iOS sem abrir o app ou usar Atalho do iOS.

### 2.2. LocalSend (Transferência Direta Multiplataforma)
- Recomendado para transferências rápidas de fotos, vídeos e documentos entre **Arch Linux, iPhone, iPad, macOS e Windows** na rede local sem depender de nuvem externa (`53317` TCP/UDP).

### 2.3. Syncthing (Sincronização Contínua de Pastas)
- Serviço de usuário: `systemctl --user enable --now syncthing.service` (painel local em `http://127.0.0.1:8384`).
- Sincroniza pastas escolhidas entre Arch Linux, macOS, Windows e iOS/iPadOS (via *Möbius Sync*).
- **Boas práticas:** Sincronize apenas pastas explícitas de trabalho/documentos; nunca sincronize `~/.local/share/vaultwarden` nem chaves privadas brutas sem criptografia.

---

## 3. Cofre de Senhas — Vaultwarden em Docker (Etapa 11)

### 3.1. Arquitetura Segura no `archlinux`
- **Template sanitizado:** [docker-compose.yml](file:///home/dan/arch_dotfiles/services/vaultwarden/docker-compose.yml) e [.env.example](file:///home/dan/arch_dotfiles/services/vaultwarden/.env.example).
- **Isolamento de dados:** O volume persistente fica em `~/.local/share/vaultwarden/data` (fora do Git).
- **Exposição de rede e HTTPS obrigatório:** O container escuta exclusivamente em `127.0.0.1:8222`. Os clientes Bitwarden (Web Vault, extensões, iOS, iPadOS, macOS e Windows) exigem **HTTPS válido** (WebCrypto). Na Tailnet, exponha com certificado TLS automático do Tailscale:
  ```bash
  tailscale serve --bg --https=443 http://127.0.0.1:8222
  ```
- **Endurecimento:**
  - `VW_SIGNUPS_ALLOWED=true` somente durante a criação da sua conta inicial; em seguida defina `VW_SIGNUPS_ALLOWED=false` no `.env` e execute `docker compose up -d`.
  - Painel `/admin` desativado por padrão (`ADMIN_TOKEN` omitido).

### 3.2. Configuração dos Clientes Bitwarden Oficiais
Em todos os 5 ambientes (**Arch Linux**, **macOS**, **Windows**, **iPhone** e **iPad**):
1. Na tela de login do cliente oficial **Bitwarden**, selecione **Self-hosted** (Auto-hospedado).
2. Informe a URL HTTPS da máquina na Tailnet (`https://archlinux.<sua-tailnet>.ts.net`).
3. Faça login e valide criação + sincronização de item.

### 3.3. Backup Consistente e Teste de Restauração Isolada
- **Criar backup quente consistente (SQLite `.backup` + chaves RSA + anexos):**
  ```bash
  ~/arch_dotfiles/services/vaultwarden/backup-vaultwarden.sh
  ```
- **Validar integridade e restauração em diretório temporário isolado (sem sobrescrever o cofre ativo):**
  ```bash
  ~/arch_dotfiles/services/vaultwarden/verify-restore.sh
  ```
