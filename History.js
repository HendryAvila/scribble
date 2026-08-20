.pragma library

function load(text) {
    if (!text || typeof text !== "string") return [];
    var trimmed = text.trim();
    if (!trimmed) return [];
    try {
        var parsed = JSON.parse(trimmed);
        if (!Array.isArray(parsed)) return [];
        return parsed;
    } catch (e) {
        return [];
    }
}

function append(entries, entry, limit) {
    var src = Array.isArray(entries) ? entries : [];
    var copy = src.slice();
    copy.unshift(entry);
    var n = Number(limit);
    if (!isFinite(n) || n <= 0) n = 50;
    n = Math.floor(n);
    if (copy.length > n) copy = copy.slice(0, n);
    return copy;
}

function evict(entries, limit) {
    var src = Array.isArray(entries) ? entries : [];
    var n = Number(limit);
    if (!isFinite(n) || n <= 0) n = 50;
    n = Math.floor(n);
    if (src.length <= n) return { keep: src.slice(), removed: [] };
    return { keep: src.slice(0, n), removed: src.slice(n) };
}
