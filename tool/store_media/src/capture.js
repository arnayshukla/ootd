import { spawnSync } from 'node:child_process';
import path from 'node:path';
import { ensureDir, fromRoot, loadManifest } from './config.js';

const manifest = await loadManifest();
const requestedTarget = process.argv.find((arg) => arg.startsWith('--target='))?.split('=')[1];
const nativeCapture = process.argv.includes('--native');
const targets = requestedTarget
  ? manifest.targets.filter((target) => target.id === requestedTarget)
  : manifest.targets;

if (targets.length === 0) throw new Error(`Unknown capture target: ${requestedTarget}`);

if (!nativeCapture) {
  for (const target of targets) {
    const result = spawnSync(
      'flutter',
      [
        'test',
        'test/store_media_capture_test.dart',
        '--no-pub',
        '--reporter=expanded',
        '--update-goldens',
        '--dart-define=STORE_MEDIA_MODE=true',
        `--dart-define=STORE_MEDIA_TARGET=${target.id}`,
      ],
      { cwd: fromRoot('.'), stdio: 'inherit' },
    );
    if (result.status !== 0) process.exit(result.status ?? 1);
  }
  process.exit(0);
}

for (const target of targets) {
  const device = process.env[target.deviceEnv];
  if (!device) {
    throw new Error(
      `Set ${target.deviceEnv} to the Flutter device ID for ${target.id}. ` +
        'Run `flutter devices` to list available devices.',
    );
  }

  const output = fromRoot(path.join(manifest.outputs.rawCaptures, target.id));
  await ensureDir(output);
  const result = spawnSync(
    'flutter',
    [
      'drive',
      '--driver=test_driver/integration_test.dart',
      '--target=integration_test/store_media_capture_test.dart',
      `--device-id=${device}`,
      '--dart-define=STORE_MEDIA_MODE=true',
      `--dart-define=STORE_MEDIA_TARGET=${target.id}`,
    ],
    {
      cwd: fromRoot('.'),
      env: { ...process.env, STORE_MEDIA_OUTPUT_DIR: output },
      stdio: 'inherit',
    },
  );
  if (result.status !== 0) process.exit(result.status ?? 1);
}
