import test from 'node:test';
import assert from 'node:assert/strict';
import { loadManifest } from '../src/config.js';

test('manifest contains the complete English listing package', async () => {
  const manifest = await loadManifest();
  assert.equal(manifest.scenes.length, 6);
  assert.equal(manifest.targets.length, 4);
  assert.ok(manifest.metadata.name.length <= 30);
  assert.ok(manifest.metadata.appStoreSubtitle.length <= 30);
  assert.ok(manifest.metadata.playShortDescription.length <= 80);
  assert.deepEqual(manifest.targets.map((target) => target.sceneCount), [6, 6, 6, 4]);
});
