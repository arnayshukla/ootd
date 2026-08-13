import fs from 'node:fs/promises';
import path from 'node:path';
import sharp from 'sharp';
import { ensureDir, escapeXml, fromRoot, loadManifest } from './config.js';

const manifest = await loadManifest();
const outputRoot = fromRoot(manifest.outputs.rendered);
await ensureDir(outputRoot);

function screenshotSvg(target, caption, screenshot, fontFamily) {
  const isLandscape = target.width > target.height;
  const uiOnly = target.uiOnly === true;
  if (uiOnly) return null;
  const margin = Math.round(target.width * (target.frame === 'tablet' ? 0.10 : 0.12));
  const headingY = Math.round(target.height * 0.10);
  const fontSize = Math.round(target.width * (target.frame === 'tablet' ? 0.067 : 0.074));
  const deviceTop = Math.round(target.height * (isLandscape ? 0.18 : 0.22));
  const deviceWidth = target.width - margin * 2;
  const deviceHeight = target.height - deviceTop - Math.round(target.height * 0.03);
  const radius = Math.round(target.width * 0.055);
  const words = caption.split(' ');
  const lines = [];
  const maximumCharacters = target.frame === 'tablet' ? 34 : 25;
  for (const word of words) {
    const current = lines.at(-1);
    if (!current || `${current} ${word}`.length > maximumCharacters) lines.push(word);
    else lines[lines.length - 1] = `${current} ${word}`;
  }
  const lineHeight = Math.round(fontSize * 1.02);
  const firstLineY = headingY - Math.round(((lines.length - 1) * lineHeight) / 2);
  const captionText = lines
    .map((line, index) => `<tspan x="${target.width / 2}" y="${firstLineY + index * lineHeight}">${escapeXml(line)}</tspan>`)
    .join('');
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${target.width}" height="${target.height}">
    <rect width="100%" height="100%" fill="${manifest.brand.palette.canvas}"/>
    <circle cx="${Math.round(target.width * .88)}" cy="${Math.round(target.height * .08)}" r="${Math.round(target.width * .18)}" fill="${manifest.brand.palette.butter}" opacity=".48"/>
    <text text-anchor="middle" dominant-baseline="middle" fill="${manifest.brand.palette.ink}" font-family="${fontFamily}" font-size="${fontSize}" font-weight="600">${captionText}</text>
    <rect x="${margin}" y="${deviceTop}" width="${deviceWidth}" height="${deviceHeight}" rx="${radius}" fill="${manifest.brand.palette.ink}" opacity=".12"/>
    <rect x="${margin + 3}" y="${deviceTop + 3}" width="${deviceWidth - 6}" height="${deviceHeight - 6}" rx="${radius - 3}" fill="${manifest.brand.palette.surface}"/>
    <image href="data:image/png;base64,${screenshot.toString('base64')}" x="${margin + 9}" y="${deviceTop + 9}" width="${deviceWidth - 18}" height="${deviceHeight - 18}" preserveAspectRatio="xMidYMin meet" clip-path="inset(0 round ${radius - 9}px)"/>
  </svg>`;
}

for (const target of manifest.targets) {
  const targetOutput = path.join(outputRoot, target.id);
  await ensureDir(targetOutput);
  const scenes = manifest.scenes.slice(0, target.sceneCount);
  for (const [index, scene] of scenes.entries()) {
    const sourcePath = fromRoot(path.join(manifest.outputs.rawCaptures, target.id, `${scene.id}.png`));
    let screenshot;
    try {
      screenshot = await fs.readFile(sourcePath);
    } catch {
      throw new Error(`Missing raw capture: ${path.relative(fromRoot('.'), sourcePath)}. Run media:capture first.`);
    }
    const outputPath = path.join(targetOutput, `${String(index + 1).padStart(2, '0')}-${scene.id}.png`);
    if (target.uiOnly) {
      await sharp(screenshot)
        .resize(target.width, target.height, { fit: 'cover', position: 'top' })
        .png({ compressionLevel: 9 })
        .toFile(outputPath);
    } else {
      const svg = screenshotSvg(target, scene.caption, screenshot, 'Georgia, serif');
      await sharp(Buffer.from(svg)).png({ compressionLevel: 9 }).toFile(outputPath);
    }
  }
}

async function renderGraphic(key, filename, includeMark = true) {
  const graphic = manifest.graphics[key];
  if (key === 'openGraph') {
    const background = fromRoot('store_media/source/social-card-background.png');
    const overlay = `<svg xmlns="http://www.w3.org/2000/svg" width="${graphic.width}" height="${graphic.height}">
      <text x="72" y="235" fill="${manifest.brand.palette.ink}" font-family="Georgia, serif" font-size="64" font-weight="600">
        <tspan x="72" dy="0">Your real wardrobe.</tspan>
        <tspan x="72" dy="1.05em">Your next look.</tspan>
      </text>
      <text x="76" y="505" fill="${manifest.brand.palette.moss}" font-family="Arial, sans-serif" font-size="28" font-weight="700" letter-spacing="4">OOTD</text>
    </svg>`;
    await sharp(background)
      .resize(graphic.width, graphic.height, { fit: 'cover', position: 'right' })
      .composite([{ input: Buffer.from(overlay) }])
      .png({ compressionLevel: 9 })
      .toFile(path.join(outputRoot, filename));
    return;
  }
  const icon = await fs.readFile(fromRoot(manifest.brand.icons.adaptiveForeground), 'utf8');
  const mark = includeMark
    ? `<g transform="translate(${Math.round(graphic.width * .57)} 0) scale(${graphic.height / 1080})">${icon.replace(/<\/?svg[^>]*>/g, '')}</g>`
    : '';
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${graphic.width}" height="${graphic.height}">
    <rect width="100%" height="100%" fill="${manifest.brand.palette.canvas}"/>
    <rect x="0" y="0" width="${Math.round(graphic.width * .13)}" height="100%" fill="${manifest.brand.palette.coral}"/>
    <circle cx="${Math.round(graphic.width * .89)}" cy="${Math.round(graphic.height * .08)}" r="${Math.round(graphic.height * .33)}" fill="${manifest.brand.palette.butter}" opacity=".52"/>
    ${mark}
    <text x="${Math.round(graphic.width * .20)}" y="${Math.round(graphic.height * .42)}" fill="${manifest.brand.palette.ink}" font-family="Georgia, serif" font-size="${Math.round(graphic.height * .10)}" font-weight="600">
      <tspan x="${Math.round(graphic.width * .20)}" dy="0">Your real wardrobe.</tspan>
      <tspan x="${Math.round(graphic.width * .20)}" dy="1.1em">Your next look.</tspan>
    </text>
    <text x="${Math.round(graphic.width * .20)}" y="${Math.round(graphic.height * .78)}" fill="${manifest.brand.palette.moss}" font-family="Arial, sans-serif" font-size="${Math.round(graphic.height * .045)}" font-weight="700" letter-spacing="2">OOTD</text>
  </svg>`;
  await sharp(Buffer.from(svg)).png({ compressionLevel: 9 }).toFile(path.join(outputRoot, filename));
}

await renderGraphic('playFeature', 'play-feature-1024x500.png');
await renderGraphic('openGraph', 'open-graph-1200x630.png');
console.log(`Rendered store media to ${path.relative(fromRoot('.'), outputRoot)}`);
