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
    translations = {
        "Sunny": "Soleado",
        "Clear": "Despejado",
        "Partly cloudy": "Parcialmente nublado",
        "Cloudy": "Nublado",
        "Overcast": "Cubierto",
        "Mist": "Neblina",
        "Fog": "Niebla",
        "Light rain": "Lluvia ligera",
        "Moderate rain": "Lluvia moderada",
        "Heavy rain": "Lluvia intensa",
        "Light drizzle": "Llovizna",
        "Patchy rain nearby": "Lluvia dispersa",
        "Patchy light rain": "Lluvia ligera dispersa",
        "Patchy rain possible": "Probabilidad de lluvia",
        "Thundery outbreaks possible": "Tormentas posibles",
        "Light snow": "Nieve ligera"
    }
    return translations.get(desc, desc)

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
