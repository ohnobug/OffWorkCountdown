// Development-only: extract the actual prototype navigation SVG geometry.
// Run tools/render-v16-reference.ps1 first to produce its rendered DOM.
const fs=require('node:fs'), path=require('node:path');
const {Resvg}=require('../lib/design-tools/node_modules/@resvg/resvg-js');
const root=path.resolve(__dirname,'..');
const dom=fs.readFileSync(path.join(root,'lib/design-parity/reference/page-0-dom.html'),'utf8');
const nav=dom.match(/<nav id="nav">([\s\S]*?)<\/nav>/)?.[1];
if(!nav)throw new Error('Rendered prototype navigation was not found.');
const svgs=[...nav.matchAll(/<svg[^>]*>([\s\S]*?)<\/svg>/g)].map(m=>m[1]);
if(svgs.length!==9)throw new Error(`Expected 9 SVG navigation icons, got ${svgs.length}`);
const out=path.join(root,'assets/ui');fs.mkdirSync(out,{recursive:true});
for(let i=0;i<svgs.length;i++)for(const [name,color]of Object.entries({normal:'#536175',selected:'#245fc9',blue:'#3975e9',white:'#ffffff'})){
 const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 24 24" fill="none" stroke="${color}" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round">${svgs[i]}</svg>`;
 fs.writeFileSync(path.join(out,`nav-${i}-${name}.png`),new Resvg(svg).render().asPng());
}
console.log('Generated 9 original SVG icons in 4 UI states.');
