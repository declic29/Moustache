// tools/windows/set_icon.js — Met l'icône de Moustache et le nom du jeu dans l'exécutable de LÖVE
// (24/12/2026). Utilisé par tools/windows/build_windows.sh (bibliothèque npm « resedit », pur JavaScript).
// Usage : node set_icon.js <love.exe> <icone.ico> <sortie.exe> <version n.n.n.n>
const fs = require("fs");
const RE = require("resedit");

const [input, icoPath, output, version] = process.argv.slice(2);
const exe = RE.NtExecutable.from(fs.readFileSync(input));
const res = RE.NtExecutableResource.from(exe);

// icône : remplace le groupe d'icônes n° 1 de LÖVE
const ico = RE.Data.IconFile.from(fs.readFileSync(icoPath));
RE.Resource.IconGroupEntry.replaceIconsForResource(res.entries, 1, 1033, ico.icons.map((i) => i.data));

// informations de version (Propriétés du fichier → Détails)
const NAME = "Moustache et La Patte Du Destin";
const v = (version || "1.0.0.0").split(".").map((n) => parseInt(n, 10) || 0);
while (v.length < 4) v.push(0);
const infos = RE.Resource.VersionInfo.fromEntries(res.entries);
const vi = infos.length > 0 ? infos[0] : RE.Resource.VersionInfo.createEmpty();
vi.setFileVersion(v[0], v[1], v[2], v[3], 1033);
vi.setProductVersion(v[0], v[1], v[2], v[3], 1033);
const langs = vi.getAllLanguagesForStringValues();
const targets = langs.length > 0 ? langs : [{ lang: 1033, codepage: 1200 }];
for (const l of targets) {
  vi.setStringValues(l, {
    ProductName: NAME,
    FileDescription: NAME,
    CompanyName: "Oxy Game",
    LegalCopyright: "Oxy Game — moteur LÖVE (licence zlib)",
    OriginalFilename: "Moustache.exe",
    InternalName: "Moustache",
    FileVersion: v.join("."),
    ProductVersion: v.join("."),
  });
}
vi.outputToResourceEntries(res.entries);
res.outputResource(exe);
fs.writeFileSync(output, Buffer.from(exe.generate()));
console.log("icône et nom :", output);
