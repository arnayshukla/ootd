import fs from 'node:fs/promises';
import path from 'node:path';
import sharp from 'sharp';
import { ensureDir, fromRoot, loadManifest } from './config.js';

const manifest = await loadManifest();
const output = fromRoot('assets/brand/generated');
await ensureDir(output);

async function render(source, name, width, options = {}) {
  const input = await fs.readFile(fromRoot(source));
  let pipeline = sharp(input).resize(width, width, { fit: 'contain' });
  if (options.flatten) pipeline = pipeline.flatten({ background: options.flatten });
  await pipeline.png({ compressionLevel: 9, palette: false }).toFile(path.join(output, name));
}

await Promise.all([
  render(manifest.brand.icons.master, 'ios-light-1024.png', 1024, { flatten: manifest.brand.palette.moss }),
  render(manifest.brand.icons.dark, 'ios-dark-1024.png', 1024, { flatten: manifest.brand.palette.ink }),
  render(manifest.brand.icons.tinted, 'ios-tinted-1024.png', 1024, { flatten: '#161616' }),
  render(manifest.brand.icons.adaptiveForeground, 'android-foreground-1080.png', 1080),
  render(manifest.brand.icons.monochrome, 'android-monochrome-1080.png', 1080),
  render(manifest.brand.icons.master, 'play-store-512.png', 512, { flatten: manifest.brand.palette.moss }),
  render(manifest.brand.icons.master, 'apple-touch-icon-180.png', 180, { flatten: manifest.brand.palette.moss }),
  render(manifest.brand.icons.master, 'favicon-48.png', 48, { flatten: manifest.brand.palette.moss }),
]);

console.log(`Rendered brand assets to ${path.relative(fromRoot('.'), output)}`);
