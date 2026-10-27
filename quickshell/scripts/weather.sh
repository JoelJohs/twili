#!/usr/bin/env bash
# Weather collector for Twili QuickShell Dashboard
# Lightweight wttr.in cache reader with offline fallback

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/twili"
CACHE_FILE="$CACHE_DIR/weather.json"
mkdir -p "$CACHE_DIR" 2>/dev/null

# Check if cache is fresh (< 15 mins = 900 seconds)
if [ -f "$CACHE_FILE" ]; then
    NOW=$(date +%s)
    MTIME=$(stat -c %Y "$CACHE_FILE" 2>/dev/null || stat -f %m "$CACHE_FILE" 2>/dev/null || echo 0)
    DIFF=$(( NOW - MTIME ))
    if [ "$DIFF" -lt 900 ] && [ -s "$CACHE_FILE" ]; then
        cat "$CACHE_FILE"
        exit 0
    fi
fi

RAW=$(curl -s -m 3 "http://wttr.in/?format=j1" 2>/dev/null)

if [ -n "$RAW" ]; then
    PARSED=$(python3 -c '
import sys, json

def get_icon(code, desc):
    d = desc.lower()
    if "thunder" in d or "storm" in d:
        return "󰙾"
    elif "snow" in d or "sleet" in d:
        return "󰼶"
    elif "rain" in d or "drizzle" in d or "shower" in d:
        return "󰖗"
    elif "fog" in d or "mist" in d or "haze" in d:
        return "󰖑"
    elif "cloud" in d or "overcast" in d:
        if "partly" in d:
            return "󰖕"
        return "󰖐"
    elif "sunny" in d or "clear" in d:
        return "󰖙"
    return "󰖕"

def translate_desc(desc):
    d = desc.lower().strip()
    if "thunder" in d or "storm" in d:
        return "Tormenta"
    elif "light rain shower" in d or "patchy light rain" in d:
        return "Chubascos ligeros"
    elif "heavy rain" in d:
        return "Lluvia intensa"
    elif "moderate rain" in d or "rain shower" in d:
        return "Lluvia moderada"
    elif "light rain" in d or "drizzle" in d:
        return "Lluvia ligera"
    elif "rain" in d:
        return "Lluvia"
    elif "snow" in d or "sleet" in d:
        return "Nieve"
    elif "partly cloudy" in d:
        return "Parcialmente nublado"
    elif "overcast" in d:
        return "Cielo cubierto"
    elif "cloudy" in d:
        return "Nublado"
    elif "fog" in d or "mist" in d or "haze" in d:
        return "Neblina"
    elif "sunny" in d:
        return "Soleado"
    elif "clear" in d:
        return "Despejado"
    return desc.capitalize()

try:
    data = json.loads(sys.stdin.read())
    cond = data["current_condition"][0]
    temp = cond.get("temp_C", "--")
    feels = cond.get("FeelsLikeC", temp)
    humidity = cond.get("humidity", "--")
    raw_desc = cond.get("weatherDesc", [{}])[0].get("value", "Despejado")
    code = cond.get("weatherCode", "113")
    
    city = "Local"
    try:
        city = data.get("nearest_area", [{}])[0].get("areaName", [{}])[0].get("value", "Local")
    except Exception:
        pass

    res = {
        "temp": f"{temp}°C",
        "feels_like": f"{feels}°C",
        "humidity": f"{humidity}%",
        "condition": translate_desc(raw_desc),
        "icon": get_icon(code, raw_desc),
        "city": city
    }
    print(json.dumps(res, ensure_ascii=False))
except Exception:
    sys.exit(1)
' <<< "$RAW" 2>/dev/null)

    if [ -n "$PARSED" ]; then
        echo "$PARSED" > "$CACHE_FILE"
        echo "$PARSED"
        exit 0
    fi
fi

# Fallback to cache if exists
if [ -s "$CACHE_FILE" ]; then
    cat "$CACHE_FILE"
    exit 0
fi

# Offline fallback
cat <<EOF
{"temp":"--","feels_like":"--","humidity":"--","condition":"Sin conexión","icon":"󰖐","city":"Local"}
EOF
