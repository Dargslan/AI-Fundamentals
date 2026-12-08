#!/usr/bin/env bash
# hwcheck.sh - AI Fundamentals on Linux, Day 01
# Read-only hardware check: can this box run a local LLM?
# Usage: bash hwcheck.sh            (no root needed)
#        bash hwcheck.sh | tee ~/ai-lab/hw-baseline.txt
set -u

have() { command -v "$1" >/dev/null 2>&1; }
line() { printf '%-14s %s\n' "$1" "$2"; }
warn=()

echo "=== AI on Linux - hardware check ($(date '+%Y-%m-%d %H:%M')) ==="

# --- OS ---------------------------------------------------------------
os="unknown"; [ -r /etc/os-release ] && os=$(. /etc/os-release && echo "${PRETTY_NAME:-unknown}")
line "OS:" "$os"
line "Kernel:" "$(uname -r)"
virt="none"; have systemd-detect-virt && virt=$(systemd-detect-virt 2>/dev/null || true)
line "Virtual:" "${virt:-none}"

# --- CPU --------------------------------------------------------------
cpu=$(grep -m1 'model name' /proc/cpuinfo 2>/dev/null | cut -d: -f2- | sed 's/^ *//')
[ -z "$cpu" ] && cpu=$(uname -m)
line "CPU:" "$cpu"
line "Threads:" "$(nproc)"
flags=$(grep -m1 -E '^(flags|Features)' /proc/cpuinfo 2>/dev/null)
simd=""
for f in avx2 avx512f neon asimd; do
  echo "$flags" | grep -qw "$f" && simd="$simd $f"
done
s=${simd# }; line "SIMD:" "${s:-none found}"
if [ "$(uname -m)" = "x86_64" ] && ! echo "$simd" | grep -q avx2; then
  warn+=("No AVX2: CPU inference will be very slow.")
fi

# --- Memory -----------------------------------------------------------
ram_kb=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
avail_kb=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)
swap_kb=$(awk '/^SwapTotal:/ {print $2}' /proc/meminfo)
ram_gb=$(( (ram_kb + 524288) / 1048576 ))
line "RAM:" "${ram_gb} GB total, $(( avail_kb / 1048576 )) GB available"
line "Swap:" "$(( swap_kb / 1048576 )) GB"

# --- GPU --------------------------------------------------------------
vram_gb=0; gpu="none detected"
if have lspci; then
  g=$(lspci 2>/dev/null | grep -Ei 'vga|3d controller|display' | cut -d: -f3- | sed 's/^ *//' | paste -sd ';' -)
  [ -n "$g" ] && gpu="$g"
else
  warn+=("lspci missing: install pciutils (apt install pciutils / dnf install pciutils).")
fi
line "GPU:" "$gpu"
if have nvidia-smi; then
  if v=$(nvidia-smi --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | sort -n | tail -1); then
    vram_gb=$(( (v + 512) / 1024 ))
    line "NVIDIA VRAM:" "${vram_gb} GB (driver OK)"
  else
    warn+=("nvidia-smi found but the driver is not talking. Fixed on Day 12.")
  fi
elif echo "$gpu" | grep -qi nvidia; then
  warn+=("NVIDIA GPU found but no driver yet. Fixed on Day 12.")
fi
for f in /sys/class/drm/card*/device/mem_info_vram_total; do
  [ -r "$f" ] || continue
  a=$(( $(cat "$f") / 1073741824 ))
  [ "$a" -gt "$vram_gb" ] && vram_gb=$a && line "AMD VRAM:" "${a} GB"
done

# --- Disk -------------------------------------------------------------
free_gb=$(df -BG --output=avail "$HOME" | tail -1 | tr -dc '0-9')
line "Disk free:" "${free_gb} GB in $HOME"
[ "${free_gb:-0}" -lt 50 ] && warn+=("Less than 50 GB free: models are big files.")
if have lsblk; then
  src=$(df --output=source "$HOME" | tail -1)
  rota=$(lsblk -no ROTA "$src" 2>/dev/null | head -1 | tr -d ' ')
  case "$rota" in
    0) line "Disk type:" "SSD/NVMe" ;;
    1) line "Disk type:" "spinning HDD"; warn+=("HDD: model loading will be slow.") ;;
    *) line "Disk type:" "unknown" ;;
  esac
fi

# --- Verdict ----------------------------------------------------------
echo
echo "=== What fits on this box (approx, Q4 models) ==="
if   [ "$vram_gb" -ge 16 ]; then tier="GPU-16"; msg="7-8B very fast, 14B fast, ~30B Q4 possible."
elif [ "$vram_gb" -ge 8 ];  then tier="GPU-8";  msg="7-8B fast, 14B with partial offload."
elif [ "$ram_gb" -ge 32 ];  then tier="CPU-32"; msg="7-8B usable on CPU, 14B slow. GPU would help."
elif [ "$ram_gb" -ge 15 ];  then tier="CPU-16"; msg="1-4B smooth, 7-8B Q4 slow but works."
else                             tier="CPU-SMALL"; msg="1-3B models only. Consider more RAM."
fi
line "Tier:" "$tier"
line "Fits:" "$msg"

if [ "${#warn[@]}" -gt 0 ]; then
  echo; echo "=== Warnings ==="
  for w in "${warn[@]}"; do echo "! $w"; done
fi
echo; echo "Course ready: every lab has a CPU path. See you on Day 02."
