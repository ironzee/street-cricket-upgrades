// Visual regression diff. Usage: node diff.mjs before.png after.png diff.png
import fs from 'fs';
import { PNG } from 'pngjs';
import pixelmatch from 'pixelmatch';
const [a, b, out] = process.argv.slice(2);
const A = PNG.sync.read(fs.readFileSync(a)), B = PNG.sync.read(fs.readFileSync(b));
if (A.width !== B.width || A.height !== B.height) { console.log('size mismatch'); process.exit(2); }
const D = new PNG({ width: A.width, height: A.height });
const n = pixelmatch(A.data, B.data, D.data, A.width, A.height, { threshold: 0.1 });
fs.writeFileSync(out, PNG.sync.write(D));
console.log(`changed pixels: ${n} (${(100 * n / (A.width * A.height)).toFixed(2)}%)`);
