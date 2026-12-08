#!/usr/bin/env bash
# apply-perf-tuning.sh — System-level performance & stability tuning for Intel i7-7500U (Kaby Lake)
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
    echo "Run with sudo: sudo bash $0" >&2
    exit 1
fi

echo "[1/4] Enabling thermald & throttled (prevents Dell EC premature PL1 throttling on i7-7500U)..."
systemctl enable --now thermald.service 2>/dev/null || true
systemctl enable --now throttled.service 2>/dev/null || systemctl enable --now lenovo_fix.service 2>/dev/null || true

echo "[2/4] Configuring 8G lz4 Zram swap (priority 100, zero disk I/O stalls)..."
cat << 'EOF' > /etc/systemd/system/zram-swap.service
[Unit]
Description=Compressed RAM Swap (zram lz4)
After=local-fs.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/bin/sh -c 'modprobe zram && DEV=$(zramctl --find --size 8G --algorithm lz4) && mkswap -U clear "$DEV" && swapon --priority 100 "$DEV"'
ExecStop=/bin/sh -c 'for d in /dev/zram*; do [ -b "$d" ] && swapoff "$d" 2>/dev/null && zramctl --reset "$d" 2>/dev/null || true; done'

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable --now zram-swap.service

echo "[3/4] Applying low-latency VM & VFS sysctl parameters..."
cat << 'EOF' > /etc/sysctl.d/99-dynamite-perf.conf
vm.swappiness = 100
vm.page-cluster = 0
vm.vfs_cache_pressure = 50
vm.dirty_background_ratio = 5
vm.dirty_ratio = 10
kernel.nmi_watchdog = 0
net.core.wmem_default = 2097152
net.core.rmem_default = 2097152
net.core.default_qdisc = fq
net.ipv4.tcp_congestion_control = bbr
EOF
sysctl --system >/dev/null

echo "[4/4] Enabling Intel HD 620 Framebuffer Compression (i915 FBC)..."
cat << 'EOF' > /etc/modprobe.d/i915-perf.conf
options i915 enable_fbc=1
EOF

echo "Done! Active swaps:"
swapon --show
