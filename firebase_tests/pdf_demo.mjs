// PDF minimal, écrit à la main pour ne pas ajouter de fichier binaire au dépôt.
// Une page sans texte imite un document scanné.

const echapper = (s) => s.replace(/œ/g, '\x9c').replace(/—/g, '\x97').replace(/’/g, "'").replace(/[\\()]/g, '\\$&');

function lignes(texte, largeur = 88) {
  const sortie = [];
  for (const paragraphe of texte.split('\n')) {
    let ligne = '';
    for (const mot of paragraphe.split(' ')) {
      if (`${ligne} ${mot}`.length > largeur) {
        sortie.push(ligne);
        ligne = mot;
      } else ligne = ligne ? `${ligne} ${mot}` : mot;
    }
    sortie.push(ligne, '');
  }
  return sortie;
}

export function pdf(pages) {
  const objets = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    `<< /Type /Pages /Count ${pages.length} /Kids [${pages.map((_, i) => `${4 + 2 * i} 0 R`).join(' ')}] >>`,
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
  ];
  pages.forEach((texte, i) => {
    const dessin = texte
      ? `BT /F1 12 Tf 56 780 Td 17 TL ${lignes(texte).map((l) => `(${echapper(l)}) Tj T*`).join('\n')} ET`
      : '0.85 g 56 400 480 380 re f';
    objets.push(
      `<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R >> >> /Contents ${5 + 2 * i} 0 R >>`,
      `<< /Length ${Buffer.byteLength(dessin, 'latin1')} >>\nstream\n${dessin}\nendstream`,
    );
  });
  let corps = '%PDF-1.4\n';
  const positions = objets.map((o, i) => {
    const p = corps.length;
    corps += `${i + 1} 0 obj\n${o}\nendobj\n`;
    return p;
  });
  const debut = corps.length;
  corps += `xref\n0 ${objets.length + 1}\n0000000000 65535 f \n`
    + positions.map((p) => `${String(p).padStart(10, '0')} 00000 n \n`).join('')
    + `trailer\n<< /Size ${objets.length + 1} /Root 1 0 R >>\nstartxref\n${debut}\n%%EOF\n`;
  return Buffer.from(corps, 'latin1');
}
