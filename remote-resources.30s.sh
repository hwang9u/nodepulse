#!/bin/bash

# SwiftBar plugin: remote CPU, RAM, and GPU monitor.
# Connection settings are written by install.sh and are intentionally not
# committed to the repository.

set -u

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_FILE="${GROUNDX_MONITOR_CONFIG:-$SCRIPT_DIR/groundx-monitor.env}"
if [ -r "$CONFIG_FILE" ]; then
  # shellcheck disable=SC1090
  . "$CONFIG_FILE"
fi

REMOTE_HOST="${GROUNDX_MONITOR_HOST:-}"
REMOTE_USER="${GROUNDX_MONITOR_USER:-}"
REMOTE_PORT="${GROUNDX_MONITOR_PORT:-22}"

if [ -z "$REMOTE_HOST" ] || [ -z "$REMOTE_USER" ]; then
  printf '⚠ configure SSH | color=red\n'
  printf -- '---\n'
  printf 'Run: ./install.sh <host> <user> [port]\n'
  exit 0
fi

SSH_ARGS=(
  /usr/bin/ssh
  -o BatchMode=yes
  -o ConnectTimeout=8
  -o ServerAliveInterval=5
  -o ServerAliveCountMax=1
  -p "$REMOTE_PORT"
  -l "$REMOTE_USER"
  "$REMOTE_HOST"
)

remote_metrics() {
  "${SSH_ARGS[@]}" 'bash -s' <<'REMOTE'
set -u
export LC_ALL=C

read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
total1=$((user + nice + system + idle + iowait + irq + softirq + steal))
idle1=$((idle + iowait))
sleep 0.5
read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
total2=$((user + nice + system + idle + iowait + irq + softirq + steal))
idle2=$((idle + iowait))

cpu=$(awk -v total="$((total2 - total1))" -v idle="$((idle2 - idle1))" \
  'BEGIN { if (total > 0) printf "%.0f", (1 - idle / total) * 100; else print 0 }')

read -r mem_used mem_total mem_available < <(
  free -b | awk 'NR == 2 { print $2 - $7, $2, $7 }'
)

gpu_name="Unavailable"
gpu_util="n/a"
gpu_mem_used_mib="n/a"
gpu_mem_total_mib="n/a"
if command -v nvidia-smi >/dev/null 2>&1; then
  gpu_row=$(nvidia-smi \
    --query-gpu=name,utilization.gpu,memory.used,memory.total \
    --format=csv,noheader,nounits 2>/dev/null | head -n 1)
  if [ -n "$gpu_row" ]; then
    IFS=',' read -r gpu_name gpu_util gpu_mem_used_mib gpu_mem_total_mib <<< "$gpu_row"
    gpu_name=$(printf '%s' "$gpu_name" | sed 's/^ *//; s/ *$//')
    gpu_util=$(printf '%s' "$gpu_util" | sed 's/^ *//; s/ *$//')
    gpu_mem_used_mib=$(printf '%s' "$gpu_mem_used_mib" | sed 's/^ *//; s/ *$//')
    gpu_mem_total_mib=$(printf '%s' "$gpu_mem_total_mib" | sed 's/^ *//; s/ *$//')
  fi
fi

printf 'CPU=%s\nRAM_USED_B=%s\nRAM_TOTAL_B=%s\nRAM_AVAILABLE_B=%s\n' \
  "$cpu" "$mem_used" "$mem_total" "$mem_available"
printf 'GPU_NAME=%s\nGPU_UTIL=%s\nGPU_MEM_USED_MIB=%s\nGPU_MEM_TOTAL_MIB=%s\n' \
  "$gpu_name" "$gpu_util" "$gpu_mem_used_mib" "$gpu_mem_total_mib"
REMOTE
}

human_bytes() {
  awk -v bytes="${1:-0}" \
    'BEGIN {
      if (bytes >= 1099511627776) printf "%.1f TiB", bytes / 1099511627776;
      else if (bytes >= 1073741824) printf "%.1f GiB", bytes / 1073741824;
      else if (bytes >= 1048576) printf "%.1f MiB", bytes / 1048576;
      else printf "%.0f B", bytes;
    }'
}

payload=$(remote_metrics 2>/dev/null) || {
  printf '⚠ SSH unavailable | color=red\n'
  printf -- '---\n'
  printf 'SSH 접속 실패: %s@%s:%s\n' "$REMOTE_USER" "$REMOTE_HOST" "$REMOTE_PORT"
  printf '다음 갱신 때 재시도합니다 | refresh=true\n'
  exit 0
}

cpu=$(printf '%s\n' "$payload" | awk -F= '$1 == "CPU" { print $2 }')
used_b=$(printf '%s\n' "$payload" | awk -F= '$1 == "RAM_USED_B" { print $2 }')
total_b=$(printf '%s\n' "$payload" | awk -F= '$1 == "RAM_TOTAL_B" { print $2 }')
available_b=$(printf '%s\n' "$payload" | awk -F= '$1 == "RAM_AVAILABLE_B" { print $2 }')
gpu_name=$(printf '%s\n' "$payload" | awk -F= '$1 == "GPU_NAME" { print substr($0, index($0, "=") + 1) }')
gpu_util=$(printf '%s\n' "$payload" | awk -F= '$1 == "GPU_UTIL" { print $2 }')
gpu_mem_used_mib=$(printf '%s\n' "$payload" | awk -F= '$1 == "GPU_MEM_USED_MIB" { print $2 }')
gpu_mem_total_mib=$(printf '%s\n' "$payload" | awk -F= '$1 == "GPU_MEM_TOTAL_MIB" { print $2 }')
ram=$(awk -v used="$used_b" -v total="$total_b" \
  'BEGIN { if (total > 0) printf "%.0f", used / total * 100; else print 0 }')

# Keep each value three characters wide so the menu-bar item does not move
# when a metric changes from one to two or three digits.
printf '🖥️ C%3s%% · R%3s%% · G%3s%% | color=green\n' \
  "$cpu" "$ram" "$gpu_util"
printf -- '---\n'
printf '%s@%s:%s · SSH 원격 모니터\n' "$REMOTE_USER" "$REMOTE_HOST" "$REMOTE_PORT"
printf 'CPU 사용량: %s%%\n' "$cpu"
printf 'RAM 사용량: %s / %s (%s%%)\n' \
  "$(human_bytes "$used_b")" "$(human_bytes "$total_b")" "$ram"
printf '사용 가능 RAM: %s\n' "$(human_bytes "$available_b")"
printf 'GPU: %s\n' "$gpu_name"
printf 'GPU 사용량: %s%%\n' "$gpu_util"
printf 'GPU 메모리: %s / %s MiB\n' "$gpu_mem_used_mib" "$gpu_mem_total_mib"
printf '마지막 확인: %s\n' "$(date '+%H:%M:%S')"
printf -- '---\n'
printf '지금 새로고침 | refresh=true\n'
