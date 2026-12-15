.pragma library

// Genkender ingredienslinjer i en dansk opskriftstekst.
// En linje tæller som ingrediens hvis den:
//  - starter med en mængde ("2 dl mel", "300 g ...", "1,5 l ...", "½ ...")
//  - starter med et antalsord ("en pose gulerødder", "to løg", "fed hvidløg")
//  - starter med en punktopstilling ("- 2 æg", "* 1 løg")
//  - starter med "Salt" (salt og peber står oftest uden mængde)
// Trinnumre ("1. Rør ..."), tomme linjer, overskrifter ("Sådan gør du:"),
// tidsangivelser ("2 minutter") og ovnvarme ("200 °C") frasorteres.
// Sammen-smeltede OCR-linjer deles ved mængder og trinnumre, klippes ved
// sektionsoverskrifter og madlavningsverber, og støjfragmenter strippes.

var antalsord = ["en", "et", "to", "tre", "fire", "fem", "seks", "syv",
                 "otte", "ni", "ti", "halv", "halvt", "halve",
                 "par", "lidt", "nogle", "stk", "dåse", "ds", "bakke",
                 "fed", "bundt", "pose"];

// Madlavningsverber fra fremgangsmåden klæber tit fast i slutningen af
// en ingredienslinje, når OCR'en læser to spalter som én ("1 løg Skær |").
function klipVedVerber(tekst) {
    return tekst.replace(/\s*\b(kog|pres|sk[æa]r|steg|svits|tils[æa]t|opvarm|anret|r[øo]r|bland|h[æa]ld|drys|smag til|varm)\b.*$/i, "").trim();
}

// Fjerner tekst fra en sektionsoverskrift og frem, fx
// "2 dl mælk Sådan gør du: Rør alt sammen" => "2 dl mælk".
function klipVedAfsnitsoverskrift(tekst) {
    var udtryk = new RegExp("\\s*(s[åa]dan g[øo]r du|s[åa]dan:|fremgangsm[åa]de|tilbered(?:ning|es)|pynt:|pynt med|server(?:ing|es)?|tips?:|bem[æa]rk(?:ning)?(?:er)?|glazing|fyld:|lage:)\\b.*$", "i");
    return tekst.replace(udtryk, "").trim();
}

function rensLinje(linje) {
    var s = linje.trim().replace(/^[-*•]\s*/, "").replace(/\s+/g, " ");
    // OCR læser ofte ½ som "Y2", "¥%" osv.
    s = s.replace(/^[¥YyVv]\s*[%2½]/, "½");
    // Strip efterfølgende skilletegn og klistrede støjfragmenter
    // ("60 g serrano meds", "100 g pikantost med s", "1 løg Skær |").
    s = s.replace(/[\|\/\\]+$/, "").trim();
    s = s.replace(/\s*med\s*\S{0,2}$/i, "").trim();
    s = s.replace(/\s+\S$/, "").trim();
    return s;
}

function erIngredienslinje(linje) {
    var s = linje.trim();
    if (s === "" || s.length > 80) return false;
    if (s.charAt(s.length - 1) === ":") return false;           // overskrift
    if (/^\d+[\.\)]\s+/.test(s)) return false;                  // trin "1. Rør ..."
    if (/^\d+([.,]\d+)?\s*(min(utter)?|sek(under)?|timer?|dage?|uger?|°C)\b/i.test(s)) return false;  // tid/ovnvarme
    if (/^salt(\s|$)/i.test(s) && s.length < 40) return true;   // "Salt og peber"
    if (/^[-*•]\s*\S/.test(s)) return true;                    // punktopstilling
    if (/^(½|¼|¾)/.test(s) && s.length > 2) return true;        // brøkmængde
    if (/^\d+([.,]\d+)?(\s*[-–\/]\s*\d+([.,]\d+)?)?(\s*[x×]\s*\d+)?\s+\S/.test(s)) return true;  // starter med tal
    var forste = s.split(/\s+/)[0].toLowerCase();
    if (antalsord.indexOf(forste) !== -1 && s.indexOf(" ") !== -1) return true;  // antalsord
    return false;
}

// Ingredienslinjer er korte. En genkendt "ingrediens" med mange ord er
// næsten altid en sammen-smeltet linje, så behold kun de første 10 ord.
function begrensOrd(tekst, maks) {
    var ord = tekst.split(" ");
    if (ord.length <= maks) return tekst;
    return ord.slice(0, maks).join(" ");
}

// Deler en sammen-smeltet OCR-linje ved hvert mængde-tal (også dem med
// punktum efter, som trinnumre "4. Opvarm") og ved ordet "salt", fx
// "Salt og peber 50 g Serano 1/4 bundt persille" =>
// ["Salt og peber", "50 g Serano", "1/4 bundt persille"].
// Brøker som "1/4" holdes sammen.
function delVedMængder(tekst) {
    var talre = /(\s|^)(\d+(?:[.,]\d+)?(?:\s*\/\s*\d+)?)(\s|$|[.,):])/g;
    var saltre = /(\s)(salt)(\s)/gi;
    var positioner = [];
    var sidste = -1;
    var m;
    while ((m = talre.exec(tekst)) !== null) {
        var pos = m.index + m[1].length;
        if (pos > sidste) {
            positioner.push(pos);
            sidste = m.index + m[0].length;
        }
    }
    while ((m = saltre.exec(tekst)) !== null) {
        var spos = m.index + m[1].length;
        if (positioner.indexOf(spos) === -1) positioner.push(spos);
    }
    if (positioner.length === 0)
        return [tekst];
    positioner.sort(function (a, b) { return a - b; });

    var dele = [];
    if (positioner[0] > 0)
        dele.push(tekst.substring(0, positioner[0]).trim());
    for (var i = 0; i < positioner.length; i++) {
        var slut = (i + 1 < positioner.length) ? positioner[i + 1] : tekst.length;
        dele.push(tekst.substring(positioner[i], slut).trim());
    }
    var rensede = [];
    for (var d = 0; d < dele.length; d++) {
        if (dele[d].length > 0) rensede.push(dele[d]);
    }
    return rensede;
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
        // Klip først ved sektionsoverskrifter og verber, så fremgangsmåden
        // ikke kan blive delt op og lække ind som falske ingredienser.
        var ren = klipVedAfsnitsoverskrift(rensLinje(linjer[i]));
        if (ren === "") continue;
        ren = klipVedVerber(ren);
        if (ren === "") continue;
        var dele = delVedMængder(ren);
        for (var d = 0; d < dele.length; d++) {
            var s = klipVedVerber(begrensOrd(dele[d], 10));
            if (!erIngredienslinje(s)) continue;
            if (s.length > 0 && !findes(ud, s)) ud.push(s);
        }
    }
    return ud;
}
