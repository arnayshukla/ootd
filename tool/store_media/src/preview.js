import fs from 'node:fs/promises';
import path from 'node:path';
import { ensureDir, fromRoot, loadManifest } from './config.js';

const manifest = await loadManifest();
const output = fromRoot(manifest.outputs.preview);
await ensureDir(path.dirname(output));
const sections = manifest.targets.map((target) => {
  const cards = manifest.scenes.slice(0, target.sceneCount).map((scene, index) => {
    const image = path.relative(path.dirname(output), fromRoot(path.join(manifest.outputs.rendered, target.id, `${String(index + 1).padStart(2, '0')}-${scene.id}.png`)));
    return `<figure><img src="${image}" alt="${scene.caption}"><figcaption>${index + 1}. ${scene.caption}</figcaption></figure>`;
  }).join('');
  return `<section><h2>${target.id}</h2><div class="grid">${cards}</div></section>`;
}).join('');

await fs.writeFile(output, `<!doctype html><html><head><meta charset="utf-8"><title>OOTD store media</title><style>
body{margin:0;padding:32px;background:#20221e;color:#f7f3ec;font-family:Arial,sans-serif}h1{font-family:Georgia,serif;font-size:48px}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:24px}figure{margin:0}img{display:block;width:100%;max-height:620px;object-fit:contain;background:#f7f3ec;border-radius:14px}figcaption{padding-top:10px;color:#ded8cd}section{margin:48px 0}</style></head><body><h1>OOTD listing preview</h1>${sections}</body></html>`);
console.log(`Created ${path.relative(fromRoot('.'), output)}`);
