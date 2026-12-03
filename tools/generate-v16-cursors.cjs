// Development-only asset generator. The shipped app uses the generated PNG/CUR
// files and native Windows cursors; Node.js and resvg are not runtime dependencies.
const fs = require('node:fs');
const path = require('node:path');
const { Resvg } = require('../lib/design-tools/node_modules/@resvg/resvg-js');
const root = path.resolve(__dirname, '..');
const html = fs.readFileSync(path.join(root, 'reference/desktop-tools-v16.html'), 'utf8');
const start = html.indexOf('cursorAssets=');
const end = html.indexOf('];', start);
const images = [...html.slice(start, end).matchAll(/data:image\/png;base64,([\w+/=]+)/g)].map(m => m[0]);
if (images.length !== 25) throw new Error('Expected the 25 authoritative cursor images.');
const colors = ['#e77e9b','#d88a32','#dc87ac','#667085','#72ad53','#e2ad35','#70aa45','#a66d45','#d88a32','#6389bc','#e75b75','#e998a6','#d64e62','#df755b','#7ca9cf','#d9b44a','#e3ad35','#39a9dc','#598fc5','#df536d','#444','#a44de8','#b48b36','#8c8fe9','#e39842'];
const marks = ['', '?', '◌', '◌', '+', 'Ⅰ', '✎', '⊘', '↕', '↔', '↘', '↗', '✥', '↑', '☝', '⌖', '♙'];
const manifest = JSON.parse(fs.readFileSync(path.join(root, 'assets/cursors/manifest.json'), 'utf8'));
const options = {font:{fontFiles:['C:/Windows/Fonts/arialbd.ttf','C:/Windows/Fonts/seguisym.ttf','C:/Windows/Fonts/seguiemj.ttf'],loadSystemFonts:true}};
function png(body) {
  return new Resvg(`<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">${body}</svg>`, options).render().asPng();
}
function cur(data, hotspot) {
  const h = Buffer.alloc(22); h.writeUInt16LE(2,2); h.writeUInt16LE(1,4);
  h[6]=h[7]=64; h.writeUInt16LE(Math.round(hotspot[0]*64/40),10);
  h.writeUInt16LE(Math.round(hotspot[1]*64/40),12); h.writeUInt32LE(data.length,14); h.writeUInt32LE(22,18);
  return Buffer.concat([h,data]);
}
for (const theme of manifest) {
  const id = theme.id, dir = path.join(root, 'assets/cursors', String(id));
  const image = `<image href="${images[id]}" x="28" y="28" width="34" height="34"/>`;
  fs.writeFileSync(path.join(dir, 'role-base.png'), png(image));
  for (let i=1;i<17;i++) {
    const mark = id===24 && i===3 ? '🏀' : marks[i];
    const symbol = `<text x="22" y="34" text-anchor="middle" font-family="Arial,sans-serif" font-size="34" font-weight="bold" fill="${colors[id]}" stroke="#26374b" stroke-width=".7">${mark}</text>`;
    const bytes=png(image+symbol), file=String(i).padStart(2,'0');
    fs.writeFileSync(path.join(dir, file+'.png'), bytes);
    fs.writeFileSync(path.join(dir, file+'.cur'), cur(bytes, theme.roles[i].hotspot));
    if(i===2||i===3) fs.writeFileSync(path.join(dir, file+'-symbol.png'), png(symbol));
  }
}
console.log('Generated 400 role images directly from V16 roleSVG, plus isolated native animation layers.');
