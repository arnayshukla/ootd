import fs from 'node:fs/promises';
import path from 'node:path';
import { zipSync } from 'fflate';
import { ensureDir, fromRoot, loadManifest } from './config.js';

const manifest = await loadManifest();
const rendered = fromRoot(manifest.outputs.rendered);
const iosScreenshots = fromRoot('ios/fastlane/screenshots/en-US');
const iosMetadata = fromRoot('ios/fastlane/metadata/en-US');
const playImages = fromRoot('android/fastlane/metadata/android/en-US/images');
const playMetadata = fromRoot('android/fastlane/metadata/android/en-US');
await Promise.all([
  ensureDir(iosScreenshots),
  ensureDir(iosMetadata),
  ensureDir(path.join(playImages, 'phoneScreenshots')),
  ensureDir(path.join(playImages, 'tenInchScreenshots')),
  ensureDir(path.join(playMetadata, 'changelogs')),
]);

async function replaceCopies(sourceDir, destination, prefix = '') {
  const entries = (await fs.readdir(sourceDir)).filter((file) => file.endsWith('.png')).sort();
  for (const file of entries) await fs.copyFile(path.join(sourceDir, file), path.join(destination, `${prefix}${file}`));
}

await replaceCopies(path.join(rendered, 'app_store_iphone_69'), iosScreenshots, 'iphone-');
await replaceCopies(path.join(rendered, 'app_store_ipad_13'), iosScreenshots, 'ipad-');
await replaceCopies(path.join(rendered, 'play_phone'), path.join(playImages, 'phoneScreenshots'));
await replaceCopies(path.join(rendered, 'play_tablet'), path.join(playImages, 'tenInchScreenshots'));
await fs.copyFile(path.join(rendered, 'play-feature-1024x500.png'), path.join(playImages, 'featureGraphic.png'));
await fs.copyFile(fromRoot('assets/brand/generated/play-store-512.png'), path.join(playImages, 'icon.png'));

async function copyTree(source, destination) {
  await ensureDir(destination);
  for (const entry of await fs.readdir(source, { withFileTypes: true })) {
    const sourcePath = path.join(source, entry.name);
    const destinationPath = path.join(destination, entry.name);
    if (entry.isDirectory()) await copyTree(sourcePath, destinationPath);
    else await fs.copyFile(sourcePath, destinationPath);
  }
}

await copyTree(fromRoot('store_media/metadata/app_store/en-US'), iosMetadata);
await copyTree(fromRoot('store_media/metadata/play/en-US'), playMetadata);

const packageDir = fromRoot(manifest.outputs.packages);
await ensureDir(packageDir);
const zipPath = path.join(packageDir, `ootd-store-media-v${manifest.brand.version}.zip`);

async function collectFiles(directory, prefix, entries) {
  for (const entry of await fs.readdir(directory, { withFileTypes: true })) {
    const sourcePath = path.join(directory, entry.name);
    const archivePath = path.posix.join(prefix, entry.name);
    if (entry.isDirectory()) await collectFiles(sourcePath, archivePath, entries);
    else entries[archivePath] = new Uint8Array(await fs.readFile(sourcePath));
  }
}

const entries = {
  'manifest.yaml': new Uint8Array(await fs.readFile(fromRoot('store_media/manifest.yaml'))),
};
await collectFiles(rendered, 'rendered', entries);
await fs.writeFile(zipPath, zipSync(entries, { level: 9 }));
console.log(`Packaged ${path.relative(fromRoot('.'), zipPath)}`);
