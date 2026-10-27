#!/usr/bin/env bash
# Hardware statistics collector for Twili QuickShell Dashboard
# Lightweight, 0-dependency, outputs clean JSON

# 1. CPU
read -r _ u n s i io irq sirq st _ < /proc/stat
cpu_total=$(( ${u:-0} + ${n:-0} + ${s:-0} + ${i:-0} + ${io:-0} + ${irq:-0} + ${sirq:-0} + ${st:-0} ))
cpu_idle=$(( ${i:-0} + ${io:-0} ))

temp=$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null || echo 0)
if [ "$temp" -gt 200 ]; then
  temp=$(( temp / 1000 ))
fi

freq=$(awk '/cpu MHz/{s+=$4; c++}END{if(c>0) printf "%.2f", s/c/1000; else print 0}' /proc/cpuinfo 2>/dev/null)

# 2. RAM & Swap (kB)
read -r mem_total mem_avail swap_total swap_free < <(awk '
  /MemTotal/ {mt=$2}
  /MemAvailable/ {ma=$2}
  /SwapTotal/ {st=$2}
  /SwapFree/ {sf=$2}
  END {print mt+0, ma+0, st+0, sf+0}
' /proc/meminfo 2>/dev/null)

# 3. Network (bytes)
read -r rx tx < <(awk 'NR>2 && $1 !~ /lo:/ {rx+=$2; tx+=$10} END {print rx+0, tx+0}' /proc/net/dev 2>/dev/null)

# 4. Power Profile
profile=$(powerprofilesctl get 2>/dev/null || echo "balanced")

# 5. Top 4 processes
procs=$(ps -eo %cpu,%mem,comm --sort=-%cpu 2>/dev/null | grep -v -E "^\s*%CPU" | head -n 6 | awk '
  $0 != "" {
    cpu=$1; mem=$2; $1=""; $2=""; sub(/^[ \t]+/, "");
    if ($0 != "ps" && count < 4) {
      gsub(/"/, "\\\"", $0);
      printf "{\"name\":\"%s\",\"cpu\":\"%s\",\"mem\":\"%s\"},", $0, cpu, mem;
      count++;
    }
  }
')
procs="[${procs%,}]"

# 6. Disks (/ and /home)
disks=$(df -B1 / /home 2>/dev/null | awk '
  NR>1 {
    # Deduplicate mount points if identical device
    if (!seen[$6]++) {
      printf "{\"mount\":\"%s\",\"used\":%s,\"total\":%s,\"pct\":\"%s\"},", $6, $3, $2, $5;
    }
  }
')
disks="[${disks%,}]"

cat <<EOF
{
  "cpu_total": ${cpu_total:-0},
  "cpu_idle": ${cpu_idle:-0},
  "temp": ${temp:-0},
  "freq": "${freq:-0} GHz",
  "mem_total": ${mem_total:-0},
  "mem_avail": ${mem_avail:-0},
  "swap_total": ${swap_total:-0},
  "swap_free": ${swap_free:-0},
  "rx": ${rx:-0},
  "tx": ${tx:-0},
  "profile": "$profile",
  "disks": $disks,
  "procs": $procs
}
EOF
