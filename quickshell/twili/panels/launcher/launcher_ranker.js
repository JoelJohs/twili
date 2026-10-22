.pragma library

/**
 * launcher_ranker.js — Motor de ranking difuso de aplicaciones para Twili Launcher.
 *
 * Jerarquía de niveles (Tiers):
 *   Tier 1: Prefijo exacto en name o id.
 *   Tier 2: Subcadena continua en name o id.
 *   Tier 3: Subsecuencia ordenada no contigua (acrónimo) en name.
 *   Tier 4: Subcadena continua o prefijo en comment, keywords o exec.
 *   Tier 5: Coincidencia difusa por distancia de Levenshtein adaptativa.
 *
 * Desempate dentro de nivel: Frecency score descendente, y en caso de empate, nombre alfabético.
 * Consulta vacía: Catálogo completo ordenado por frecency score descendente.
 */

function levenshtein(a, b) {
    if (a === b) return 0;
    if (a.length === 0) return b.length;
    if (b.length === 0) return a.length;

    var matrix = [];
    for (var i = 0; i <= b.length; i++) {
        matrix[i] = [i];
    }
    for (var j = 0; j <= a.length; j++) {
        matrix[0][j] = j;
    }

    for (var i = 1; i <= b.length; i++) {
        for (var j = 1; j <= a.length; j++) {
            if (b.charAt(i - 1) === a.charAt(j - 1)) {
                matrix[i][j] = matrix[i - 1][j - 1];
            } else {
                matrix[i][j] = Math.min(
                    matrix[i - 1][j - 1] + 1, // sustitución
                    matrix[i][j - 1] + 1,     // inserción
                    matrix[i - 1][j] + 1      // borrado
                );
            }
        }
    }
    return matrix[b.length][a.length];
}

function isSubsequence(sub, str) {
    if (!sub) return true;
    if (!str) return false;
    var subIdx = 0;
    for (var i = 0; i < str.length && subIdx < sub.length; i++) {
        if (str.charAt(i) === sub.charAt(subIdx)) {
            subIdx++;
        }
    }
    return subIdx === sub.length;
}

function getMatchTier(query, entry) {
    var q = query.toLowerCase();
    var name = (entry.name || "").toLowerCase();
    var id = (entry.id || "").toLowerCase();
    var comment = (entry.comment || "").toLowerCase();
    var exec = (entry.exec || "").toLowerCase();
    var keywords = "";
    if (Array.isArray(entry.keywords)) {
        keywords = entry.keywords.join(" ").toLowerCase();
    } else if (typeof entry.keywords === "string") {
        keywords = entry.keywords.toLowerCase();
    }

    // Tier 1: Prefijo exacto en name o id
    if (name.indexOf(q) === 0 || id.indexOf(q) === 0) {
        return 1;
    }

    // Tier 2: Subcadena continua en name o id
    if (name.indexOf(q) !== -1 || id.indexOf(q) !== -1) {
        return 2;
    }

    // Tier 3: Subsecuencia ordenada no contigua (acrónimo) en name
    if (q.length >= 2 && isSubsequence(q, name)) {
        return 3;
    }

    // Tier 4: Prefijo o subcadena en comment, keywords o exec
    if (
        (comment && comment.indexOf(q) !== -1) ||
        (keywords && keywords.indexOf(q) !== -1) ||
        (exec && exec.indexOf(q) !== -1)
    ) {
        return 4;
    }

    // Tier 5: Levenshtein adaptativo según longitud de q
    var maxDist = 0;
    if (q.length >= 3 && q.length <= 5) {
        maxDist = 1;
    } else if (q.length >= 6) {
        maxDist = 2;
    }

    if (maxDist > 0) {
        if (Math.abs(name.length - q.length) <= maxDist && levenshtein(q, name) <= maxDist) {
            return 5;
        }
        var idBase = id.replace(/\.desktop$/, "");
        if (Math.abs(idBase.length - q.length) <= maxDist && levenshtein(q, idBase) <= maxDist) {
            return 5;
        }
        var words = name.split(/[\s\-_]+/);
        for (var i = 0; i < words.length; i++) {
            var w = words[i];
            if (Math.abs(w.length - q.length) <= maxDist && levenshtein(q, w) <= maxDist) {
                return 5;
            }
        }
    }

    return 0; // Sin coincidencia
}

function getFrecencyScore(id, history) {
    if (!history || !id || !history[id]) {
        return 0;
    }
    return Number(history[id].score || 0);
}

function rankEntries(query, entries, history) {
    if (!entries || !Array.isArray(entries)) {
        return [];
    }

    var cleanQuery = (query || "").trim();

    if (cleanQuery.length === 0) {
        // Consulta vacía: todo el catálogo ordenado por frecency descendente
        var allList = entries.slice();
        allList.sort(function(a, b) {
            var scoreA = getFrecencyScore(a.id, history);
            var scoreB = getFrecencyScore(b.id, history);
            if (scoreB !== scoreA) {
                return scoreB - scoreA;
            }
            var nameA = (a.name || "").toLowerCase();
            var nameB = (b.name || "").toLowerCase();
            if (nameA < nameB) return -1;
            if (nameA > nameB) return 1;
            return 0;
        });
        return allList;
    }

    var matched = [];
    for (var i = 0; i < entries.length; i++) {
        var entry = entries[i];
        var tier = getMatchTier(cleanQuery, entry);
        if (tier > 0) {
            var frecency = getFrecencyScore(entry.id, history);
            matched.push({
                entry: entry,
                tier: tier,
                frecency: frecency
            });
        }
    }

    matched.sort(function(a, b) {
        // 1. Tier menor primero (Tier 1 antes que Tier 2)
        if (a.tier !== b.tier) {
            return a.tier - b.tier;
        }
        // 2. Frecency mayor primero
        if (b.frecency !== a.frecency) {
            return b.frecency - a.frecency;
        }
        // 3. Alfabético por nombre
        var nameA = (a.entry.name || "").toLowerCase();
        var nameB = (b.entry.name || "").toLowerCase();
        if (nameA < nameB) return -1;
        if (nameA > nameB) return 1;
        return 0;
    });

    var result = [];
    for (var j = 0; j < matched.length; j++) {
        result.push(matched[j].entry);
    }
    return result;
}

// Exportación condicional CommonJS para runner headless Node.js
if (typeof module !== 'undefined' && module.exports) {
    module.exports = {
        levenshtein: levenshtein,
        isSubsequence: isSubsequence,
        getMatchTier: getMatchTier,
        getFrecencyScore: getFrecencyScore,
        rankEntries: rankEntries
    };
}
