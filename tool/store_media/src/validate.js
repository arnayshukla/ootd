import fs from 'node:fs/promises';
import path from 'node:path';
import sharp from 'sharp';
import { fromRoot, loadManifest } from './config.js';

const manifest = await loadManifest();
const errors = [];
const metadata = manifest.metadata;

function limit(label, value, maximum) {
  if ([...value].length > maximum) errors.push(`${label} is ${[...value].length} characters; maximum is ${maximum}`);
}

limit('App name', metadata.name, 30);
limit('App Store subtitle', metadata.appStoreSubtitle, 30);
limit('Play short description', metadata.playShortDescription, 80);
limit('Promotional text', metadata.promotionalText, 170);
limit('Keywords', metadata.keywords, 100);

async function validateTextFile(label, file, maximum) {
  try {
    const value = (await fs.readFile(fromRoot(file), 'utf8')).trim();
    limit(label, value, maximum);
    if (!value) errors.push(`${label} is empty`);
  } catch {
    errors.push(`Missing metadata file: ${file}`);
  }
}

await validateTextFile('App Store description', 'store_media/metadata/app_store/en-US/description.txt', 4000);
await validateTextFile('Play full description', 'store_media/metadata/play/en-US/full_description.txt', 4000);
await validateTextFile('App Store release notes', 'store_media/metadata/app_store/en-US/release_notes.txt', 4000);

async function validatePng(file, width, height, opaque = false) {
  try {
    const fileInfo = await fs.stat(file);
    if (fileInfo.size > 10 * 1024 * 1024) {
      errors.push(`${path.relative(fromRoot('.'), file)} exceeds 10 MB`);
    }
    const info = await sharp(file).metadata();
    if (info.width !== width || info.height !== height) {
      errors.push(`${path.relative(fromRoot('.'), file)} is ${info.width}x${info.height}; expected ${width}x${height}`);
    }
    if (opaque && info.hasAlpha) {
      const stats = await sharp(file).ensureAlpha().stats();
      if (stats.channels[3].min < 255) errors.push(`${path.relative(fromRoot('.'), file)} contains transparency`);
    }
  } catch {
    errors.push(`Missing or invalid PNG: ${path.relative(fromRoot('.'), file)}`);
  }
}

function relativeLuminance(hex) {
  const values = hex
    .slice(1)
    .match(/.{2}/g)
    .map((value) => parseInt(value, 16) / 255)
    .map((value) => (value <= 0.03928 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4));
  return 0.2126 * values[0] + 0.7152 * values[1] + 0.0722 * values[2];
}

function validateContrast(label, foreground, background, minimum) {
  const a = relativeLuminance(foreground);
  const b = relativeLuminance(background);
  const ratio = (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
  if (ratio < minimum) errors.push(`${label} contrast is ${ratio.toFixed(2)}; expected at least ${minimum}`);
}

validateContrast('Screenshot caption', manifest.brand.palette.ink, manifest.brand.palette.canvas, 4.5);
validateContrast('Moss label', manifest.brand.palette.moss, manifest.brand.palette.canvas, 4.5);

for (const target of manifest.targets) {
  for (const [index, scene] of manifest.scenes.slice(0, target.sceneCount).entries()) {
    await validatePng(
      fromRoot(path.join(manifest.outputs.rendered, target.id, `${String(index + 1).padStart(2, '0')}-${scene.id}.png`)),
      target.width,
      target.height,
      true,
    );
  }
}

await validatePng(fromRoot(path.join(manifest.outputs.rendered, 'play-feature-1024x500.png')), 1024, 500, true);
await validatePng(fromRoot(path.join(manifest.outputs.rendered, 'open-graph-1200x630.png')), 1200, 630, true);
await validatePng(fromRoot('assets/brand/generated/ios-light-1024.png'), 1024, 1024, true);
await validatePng(fromRoot('assets/brand/generated/play-store-512.png'), 512, 512, true);

try {
  const tinted = await sharp(fromRoot('assets/brand/generated/ios-tinted-1024.png')).raw().toBuffer({ resolveWithObject: true });
  for (let index = 0; index < tinted.data.length; index += tinted.info.channels) {
    if (tinted.data[index] !== tinted.data[index + 1] || tinted.data[index + 1] !== tinted.data[index + 2]) {
      errors.push('iOS tinted icon is not grayscale');
      break;
    }
  }
} catch {
  errors.push('Missing or invalid iOS tinted icon');
}

if (errors.length) {
  console.error(errors.map((error) => `- ${error}`).join('\n'));
  process.exit(1);
}
console.log('Store media validation passed.');
