import fs from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import YAML from 'yaml';

const packageRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
export const repoRoot = path.resolve(packageRoot, '../..');
export const manifestPath = path.join(repoRoot, 'store_media/manifest.yaml');

export async function loadManifest() {
  return YAML.parse(await fs.readFile(manifestPath, 'utf8'));
}

export function fromRoot(value) {
  return path.resolve(repoRoot, value);
}

export async function ensureDir(directory) {
  await fs.mkdir(directory, { recursive: true });
}

export function escapeXml(value) {
  return String(value)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&apos;');
}
