#!/usr/bin/env bash
# Hardware statistics collector for Twili QuickShell Dashboard
# Lightweight, 0-dependency, outputs clean JSON

# 1. CPU
read -r _ u n s i io irq sirq st _ < /proc/stat
cpu_total=$(( ${u:-0} + ${n:-0} + ${s:-0} + ${i:-0} + ${io:-0} + ${irq:-0} + ${sirq:-0} + ${st:-0} ))
cpu_idle=$(( ${i:-0} + ${io:-0} ))

# Temps (hwmon5 k10temp, hwmon4 amdgpu, hwmon3 nvme)
cpu_temp=0
for t in /sys/class/hwmon/hwmon5/temp1_input /sys/class/hwmon/hwmon*/temp1_input; do
  if [ -f "$t" ]; then
    cpu_temp=$(cat "$t" 2>/dev/null || echo 0)
    [ "$cpu_temp" -gt 200 ] && cpu_temp=$(( cpu_temp / 1000 ))
    break
  fi
done

igpu_temp=0
if [ -f /sys/class/hwmon/hwmon4/temp1_input ]; then
  igpu_temp=$(cat /sys/class/hwmon/hwmon4/temp1_input 2>/dev/null || echo 0)
  [ "$igpu_temp" -gt 200 ] && igpu_temp=$(( igpu_temp / 1000 ))
fi

nvme_temp=0
if [ -f /sys/class/hwmon/hwmon3/temp1_input ]; then
  nvme_temp=$(cat /sys/class/hwmon/hwmon3/temp1_input 2>/dev/null || echo 0)
  [ "$nvme_temp" -gt 200 ] && nvme_temp=$(( nvme_temp / 1000 ))
fi

# Fan 1 (Asus Vivobook cpu_fan)
fan1=0
for f in /sys/class/hwmon/hwmon6/fan1_input /sys/class/hwmon/hwmon*/fan1_input; do
  if [ -f "$f" ]; then
    fan1=$(cat "$f" 2>/dev/null || echo 0)
    break
  fi
done

# iGPU Busy and Freq
igpu_pct=$(cat /sys/class/drm/card1/device/gpu_busy_percent 2>/dev/null || echo 0)
igpu_raw_freq=$(cat /sys/class/drm/card1/device/hwmon/hwmon*/freq1_input 2>/dev/null || echo 0)
if [ "$igpu_raw_freq" -gt 1000000 ]; then
  igpu_freq=$(( igpu_raw_freq / 1000000 ))
else
  igpu_freq=${igpu_raw_freq:-0}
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

# 3. Network
net_iface="wlan0"
read -r rx tx net_iface < <(awk 'NR>2 && $1 !~ /lo:/ {
  gsub(/:/, "", $1);
  print $2+0, $10+0, $1;
  exit;
}' /proc/net/dev 2>/dev/null)

# 4. Power Profile
profile=$(powerprofilesctl get 2>/dev/null || echo "balanced")

# 5. Disks (/, /home, /boot)
disks=$(df -B1 / /home /boot 2>/dev/null | awk '
  NR>1 {
    if (!seen[$6]++) {
      u_gb = sprintf("%.1fG", $3 / 1073741824);
      t_gb = sprintf("%.0fG", $2 / 1073741824);
      if ($2 < 1073741824) {
        u_gb = sprintf("%.0fM", $3 / 1048576);
        t_gb = sprintf("%.0fM", $2 / 1048576);
      }
      p = $5;
      gsub(/%/, "", p);
      printf "{\"mount\":\"%s\",\"used\":\"%s\",\"total\":\"%s\",\"pct\":%s},", $6, u_gb, t_gb, p+0;
    }
  }
')
disks="[${disks%,}]"

cat <<EOF
{
  "cpu_total": ${cpu_total:-0},
  "cpu_idle": ${cpu_idle:-0},
  "cpu_temp": ${cpu_temp:-0},
  "igpu_temp": ${igpu_temp:-0},
  "nvme_temp": ${nvme_temp:-0},
  "fan1": ${fan1:-0},
  "fan2": 0,
  "igpu_pct": ${igpu_pct:-0},
  "igpu_freq": "${igpu_freq:-0} MHz",
  "freq": "${freq:-0} GHz",
  "mem_total": ${mem_total:-0},
  "mem_avail": ${mem_avail:-0},
  "rx": ${rx:-0},
  "tx": ${tx:-0},
  "iface": "${net_iface:-wlan0}",
  "profile": "$profile",
  "disks": $disks
}
EOF
