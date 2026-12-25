/** Changements qui casseraient une application déjà installée. */
export function ruptureContrats(avant, apres) {
  const r = [];
  for (const [nom, a] of Object.entries(avant)) {
    const b = apres[nom];
    if (!b) { r.push(`${nom} : action retirée`); continue; }
    if (b.version !== a.version) continue;
    for (const [champ, type] of Object.entries(a.entree)) {
      const neuf = b.entree[champ];
      if (!neuf) r.push(`${nom}.${champ} : champ retiré`);
      else if (neuf.replace('?', '') !== type.replace('?', '')) r.push(`${nom}.${champ} : ${type} devient ${neuf}`);
      else if (type.endsWith('?') && !neuf.endsWith('?')) r.push(`${nom}.${champ} : devient obligatoire`);
    }
    for (const [champ, type] of Object.entries(b.entree)) if (!(champ in a.entree) && !type.endsWith('?')) r.push(`${nom}.${champ} : nouveau champ obligatoire`);
  }
  return r;
}
