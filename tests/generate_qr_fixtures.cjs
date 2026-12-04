/* Development-only fixture generator; no Node dependency in the application.
 * Uses the qrcode-terminal encoder already bundled with npm. Output matrices
 * are checked in, so running the native tests requires neither Node nor npm.
 */
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const source = process.argv[2] || path.join(root, 'lib/analysis-tools/node-v24.23.0-win-x64/node_modules/npm/node_modules/qrcode-terminal');
const QR = require(path.join(source, 'vendor/QRCode'));
const Util = require(path.join(source, 'vendor/QRCode/QRUtil'));
const originalLength = Util.getLengthInBits;
Util.getLengthInBits = function(mode, version) { return mode === 7 ? 0 : originalLength(mode, version); };
const cases = [
  {id:'ascii', text:'https://example.com/qr-test?hello=world'},
  {id:'chinese', text:'离线二维码识别：你好，世界 👋'},
  {id:'eci_utf8', text:'ECI 中文 😀', eci:26},
  {id:'gb18030', text:'中文二维码', hex:'d6d0cec4b6feceacc2eb', eci:29},
  {id:'gbk_unspecified', text:'中文二维码', hex:'d6d0cec4b6feceacc2eb'},
  {id:'utf16be', text:'ECI 中文 😀', eci:25, utf16:true},
  {id:'latin1', text:'Grüße', hex:'4772fcdf65', eci:3},
  {id:'literal_link', text:'javascript:alert(1)'},
  {id:'binary', text:'HEX: 00 FF 00 7F', hex:'00ff007f'},
  {id:'long', text:'Offline QR long payload — 中文 😀 '.repeat(16), eci:26},
];
for (const item of cases) {
  const bytes = item.hex ? Buffer.from(item.hex,'hex') : item.utf16 ? Buffer.from(item.text,'utf16le').swap16() : Buffer.from(item.text,'utf8');
  const qr = new QR(0, 3); // Q error correction; QR8BitByte receives exact bytes.
  qr.addData(bytes.toString('latin1'));
  if (item.eci !== undefined) qr.dataList.unshift({mode:7,getLength(){return 0;},write(buffer){buffer.put(item.eci,8);}});
  qr.make();
  item.matrix = Array.from({length:qr.getModuleCount()},(_,y)=>Array.from({length:qr.getModuleCount()},(_,x)=>qr.isDark(y,x)?'1':'0').join(''));
  delete item.hex;delete item.utf16;
}
const destination = path.join(__dirname,'fixtures','qr-codes.json');
fs.mkdirSync(path.dirname(destination),{recursive:true});
fs.writeFileSync(destination, JSON.stringify({generator:'qrcode-terminal '+require(path.join(source,'package.json')).version,synthetic:true,cases}, null, 2)+'\n');
console.log('Generated '+cases.length+' synthetic QR matrices.');
