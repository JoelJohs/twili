.pragma library

// Launcher calculator. Returns null unless `text` is a complete arithmetic expression.
// Only the tokens in this whitelist ever reach eval().
var TOKENS = /^(?:\d+\.?\d*|\.\d+|[-+*\/%^()\s]|sqrt|sin|cos|tan|log|ln|pi)+$/;
var NAMES = { sqrt: "Math.sqrt", sin: "Math.sin", cos: "Math.cos", tan: "Math.tan", log: "Math.log10", ln: "Math.log", pi: "Math.PI" };

function evaluate(text) {
    var s = String(text).toLowerCase().replace(/×/g, "*").replace(/÷/g, "/").trim();
    if (s.length > 100 || !TOKENS.test(s) || !/\d|pi/.test(s) || !/[\d).i\s][-+*\/%^]|[a-z]\(/.test(s) || /\/\s*[\/*]/.test(s)) return null;
    s = s.replace(/(^|[^\d.])0+(?=\d)/g, "$1")          // 010 is ten, not octal
        .replace(/%(?!\s*[\d.(a-z])/g, "/100")          // 200*15% ; 7 % 3 stays modulo
        .replace(/(^|\()\s*-/g, "$10-")                 // JS rejects -2**2
        .replace(/\^/g, "**")
        .replace(/[a-z]+/g, function(n) { return NAMES[n] || "?"; });
    try {
        var v = eval(s);
        return typeof v === "number" && isFinite(v) ? String(Number(v.toPrecision(12))) : null;
    } catch (e) {
        return null; // still typing
    }
}
