.pragma library

// Convierte un frame ascii de cava en un array de `barCount` valores
// enteros limitados a 0..maxRange. cava separa barras con `;` (bar_delimiter)
// y cierra cada frame con `;` + salto de línea (frame_delimiter), por lo que
// el ultimo campo tras partir por ";" siempre es vacío.
function parseFrame(line, barCount, maxRange) {
    if (line === undefined || line === null) return null;
    var text = String(line).trim();
    if (!text) return null;

    var parts = text.split(";");
    var out = [];
    for (var i = 0; i < barCount; i++) {
        var raw = i < parts.length ? parts[i] : "";
        var v = parseInt(raw, 10);
        if (isNaN(v) || v < 0) v = 0;
        if (v > maxRange) v = maxRange;
        out.push(v);
    }
    return out;
}
