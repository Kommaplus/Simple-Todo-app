.pragma library

// Genkender ingredienslinjer i en dansk opskriftstekst.
// En linje tæller som ingrediens hvis den:
//  - starter med en mængde ("2 dl mel", "300 g ...", "1,5 l ...")
//  - starter med et antalsord ("en pose gulerødder", "to løg", "lidt salt")
//  - starter med en punktopstilling ("- 2 æg", "* 1 løg")
// Trinnumre ("1. Rør ..."), tomme linjer og overskrifter ("Sådan gør du:") frasorteres.

var antalsord = ["en", "et", "to", "tre", "fire", "fem", "seks", "syv",
                 "otte", "ni", "ti", "halv", "halvt", "halve",
                 "par", "lidt", "nogle", "stk", "dåse", "ds", "bakke"];

function erIngredienslinje(linje) {
    var s = linje.trim();
    if (s === "" || s.length > 80) return false;
    if (s.charAt(s.length - 1) === ":") return false;           // overskrift
    if (/^\d+[\.\)]\s+/.test(s)) return false;                  // trin "1. Rør ..."
    if (/^[-*•]\s*\S/.test(s)) return true;                    // punktopstilling
    if (/^\d+([.,]\d+)?(\s*[-–\/]\s*\d+([.,]\d+)?)?(\s*[x×]\s*\d+)?\s+\S/.test(s)) return true;  // starter med tal
    var forste = s.split(/\s+/)[0].toLowerCase();
    if (antalsord.indexOf(forste) !== -1 && s.indexOf(" ") !== -1) return true;  // antalsord
    return false;
}

function rensLinje(linje) {
    return linje.trim()
                .replace(/^[-*•]\s*/, "")
                .replace(/\s+/g, " ");
}

function findes(arr, tekst) {
    for (var i = 0; i < arr.length; i++) {
        if (arr[i].toLowerCase() === tekst.toLowerCase()) return true;
    }
    return false;
}

function parseIngredienser(tekst) {
    var ud = [];
    var linjer = tekst.split(/\r?\n/);
    for (var i = 0; i < linjer.length; i++) {
        if (!erIngredienslinje(linjer[i])) continue;
        var r = rensLinje(linjer[i]);
        if (r.length > 0 && !findes(ud, r)) ud.push(r);
    }
    return ud;
}
