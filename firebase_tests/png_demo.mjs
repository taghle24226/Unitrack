// Logo fictif dessiné à la main (disque et initiale), pour ne pas ajouter
// d'image binaire au dépôt.
import { crc32, deflateSync } from 'node:zlib';

const LETTRES = { A: ['01110', '10001', '10001', '11111', '10001', '10001', '10001'], B: ['11110', '10001', '11110', '10001', '10001', '10001', '11110'] };

export function logo(lettre, [r, g, b], cote = 96) {
  const lignes = Buffer.alloc(cote * (1 + cote * 4));
  const dessin = LETTRES[lettre], pas = Math.floor(cote / 12);
  const x0 = Math.floor((cote - 5 * pas) / 2), y0 = Math.floor((cote - 7 * pas) / 2);
  for (let y = 0; y < cote; y++) {
    for (let x = 0; x < cote; x++) {
      const p = y * (1 + cote * 4) + 1 + x * 4;
      const dedans = Math.hypot(x - cote / 2 + 0.5, y - cote / 2 + 0.5) < cote / 2 - 1;
      const encre = dessin[Math.floor((y - y0) / pas)]?.[Math.floor((x - x0) / pas)] === '1';
      lignes.set(encre ? [255, 255, 255, 255] : [r, g, b, dedans ? 255 : 0], p);
    }
  }
  const bloc = (type, donnees) => {
    const corps = Buffer.concat([Buffer.from(type), donnees]), sortie = Buffer.alloc(corps.length + 8);
    sortie.writeUInt32BE(donnees.length);
    corps.copy(sortie, 4);
    sortie.writeUInt32BE(crc32(corps), corps.length + 4);
    return sortie;
  };
  const tete = Buffer.alloc(13);
  tete.writeUInt32BE(cote, 0);
  tete.writeUInt32BE(cote, 4);
  tete.set([8, 6, 0, 0, 0], 8);
  return Buffer.concat([Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]), bloc('IHDR', tete), bloc('IDAT', deflateSync(lignes)), bloc('IEND', Buffer.alloc(0))]);
}
