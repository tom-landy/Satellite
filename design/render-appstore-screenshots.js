#!/usr/bin/env node
// Renders framed 1206x2622 App Store marketing screenshots (PNG, RGB, no alpha)
// in Satellite's Editorial Warhound Dark visual system from full-resolution
// iPhone Pro simulator captures.
//
// Usage:
//   node design/render-appstore-screenshots.js <input-dir> [output-dir]
//
// Expects headless Google Chrome (/usr/bin/google-chrome or CHROME_BIN) and
// Inter Variable / IBM Plex Serif installed on the system.

const { execFileSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');

const repoRoot = path.join(__dirname, '..');
const inputDir = process.argv[2] || path.join(repoRoot, 'build', 'screenshots-full');
const outputDir = process.argv[3] || path.join(repoRoot, 'docs', 'appstore-screenshots');
const assetsDir = path.join(repoRoot, 'Satellite', 'Assets.xcassets');
const chromeBin = process.env.CHROME_BIN || '/usr/bin/google-chrome';

const WIDTH = 1206;
const HEIGHT = 2622;

const readDataUri = filePath => `data:image/png;base64,${fs.readFileSync(filePath).toString('base64')}`;

const dishMarkSVG = (top, bottom, size = 30) => `
<svg width="${size}" height="${size}" viewBox="0 0 1024 1024" fill="none" xmlns="http://www.w3.org/2000/svg" style="display:block">
  <defs>
    <linearGradient id="m" gradientUnits="userSpaceOnUse" x1="0" y1="184" x2="0" y2="840">
      <stop offset="0" stop-color="${top}"/>
      <stop offset="1" stop-color="${bottom}"/>
    </linearGradient>
  </defs>
  <path d="M 769.7 701.1 A 315.9 315.9 0 0 1 322.9 254.3" stroke="url(#m)" stroke-width="104" stroke-linecap="round"/>
  <path d="M 546.3 477.7 L 769.7 254.3" stroke="url(#m)" stroke-width="44" stroke-linecap="round"/>
  <circle cx="769.7" cy="254.3" r="76" fill="url(#m)"/>
</svg>`;

// Subtle architectural orbital ring inspired by Satellite / Orbit geometry
const orbitalRingSVG = (color, cx, cy, r) => `
<svg class="orbital-ring" viewBox="0 0 ${WIDTH} ${HEIGHT}" fill="none" xmlns="http://www.w3.org/2000/svg">
  <circle cx="${cx}" cy="${cy}" r="${r}" stroke="${color}" stroke-width="2" stroke-opacity="0.09" stroke-dasharray="14 14"/>
  <circle cx="${cx}" cy="${cy}" r="${Math.round(r * 0.72)}" stroke="${color}" stroke-width="1.5" stroke-opacity="0.06"/>
</svg>`;

const ICON_SHOWCASE = [
  { file: 'AppIcon-orange.appiconset/AppIcon-orange.png', size: 64, glow: 'rgba(242, 85, 29, 0.35)' },
  { file: 'AppIcon-teal.appiconset/AppIcon-teal.png', size: 70, glow: 'rgba(20, 151, 176, 0.35)' },
  { file: 'AppIcon.appiconset/AppIcon.png', size: 84, glow: 'rgba(47, 107, 240, 0.50)', hero: true },
  { file: 'AppIcon-violet.appiconset/AppIcon-violet.png', size: 70, glow: 'rgba(122, 74, 240, 0.35)' },
  { file: 'AppIcon-pink.appiconset/AppIcon-pink.png', size: 64, glow: 'rgba(238, 61, 130, 0.35)' },
];

const SLIDES = [
  {
    id: '01-reader-dark',
    source: '1-reader.png',
    layout: 'hero-center',
    eyebrow: 'SATELLITE',
    showMark: true,
    headlineTop: 'Read without',
    headlineAccent: 'the noise.',
    subtitle: 'One article at a time. Swipe for the next.',
    serifHeadline: false,
    accentTop: '#A8D2FF',
    accentBottom: '#4D8DFF',
    accentText: '#84B8FF',
    bgTop: '#161B26',
    bgBottom: '#07090D',
    glowPrimary: '47, 107, 240',
    glowSecondary: '120, 180, 255',
    glowAlpha: 0.30,
    ring: { color: '#9CCBFF', cx: 603, cy: 1380, r: 740 },
    screenW: 944,
    screenH: 2052,
  },
  {
    id: '02-reader-serif',
    source: '7-serif-violet.png',
    layout: 'editorial-left',
    eyebrow: 'LIGHT & DARK  ·  SANS & SERIF',
    headlineTop: 'Built for',
    headlineAccent: 'long reads.',
    subtitle: 'New York serif, eight text sizes, zero clutter.',
    serifHeadline: true,
    accentTop: '#E4D2FF',
    accentBottom: '#A57DFF',
    accentText: '#C2A3FF',
    bgTop: '#181424',
    bgBottom: '#08070E',
    glowPrimary: '122, 74, 240',
    glowSecondary: '211, 181, 255',
    glowAlpha: 0.30,
    ring: { color: '#D3B5FF', cx: 1080, cy: 360, r: 620 },
    screenW: 944,
    screenH: 2052,
  },
  {
    id: '03-sources-grid',
    source: '5-sources.png',
    layout: 'oversized-bleed',
    eyebrow: 'YOUR SOURCES',
    headlineTop: 'Every site,',
    headlineAccent: 'in one grid.',
    subtitle: 'RSS, Atom, and JSON feeds. No account needed.',
    serifHeadline: false,
    accentTop: '#A8D2FF',
    accentBottom: '#4D8DFF',
    accentText: '#84B8FF',
    bgTop: '#141B27',
    bgBottom: '#07090E',
    glowPrimary: '47, 107, 240',
    glowSecondary: '20, 151, 176',
    glowAlpha: 0.28,
    ring: { color: '#9CCBFF', cx: 140, cy: 520, r: 640 },
    screenW: 1018,
    screenH: 2213,
  },
  {
    id: '04-starter-feeds',
    source: '13-discover.png',
    layout: 'caption-bottom',
    eyebrow: 'STARTER FEEDS',
    headlineTop: 'Start reading',
    headlineAccent: 'in seconds.',
    subtitle: 'Follow curated feeds in one tap, or paste any URL.',
    serifHeadline: false,
    accentTop: '#9CF2F5',
    accentBottom: '#2CC2D4',
    accentText: '#6CE0EC',
    bgTop: '#121D24',
    bgBottom: '#060A0E',
    glowPrimary: '20, 151, 176',
    glowSecondary: '47, 107, 240',
    glowAlpha: 0.28,
    ring: { color: '#86ECF0', cx: 603, cy: 2380, r: 680 },
    screenW: 938,
    screenH: 2039,
  },
  {
    id: '05-article-list',
    source: '10-list.png',
    layout: 'editorial-left',
    eyebrow: 'ARTICLE LIST & SEARCH',
    headlineTop: 'Scan, search,',
    headlineAccent: 'and jump in.',
    subtitle: 'Filter unread posts, find anything fast, save for later.',
    serifHeadline: false,
    accentTop: '#A8D2FF',
    accentBottom: '#4D8DFF',
    accentText: '#84B8FF',
    bgTop: '#141A26',
    bgBottom: '#07090D',
    glowPrimary: '47, 107, 240',
    glowSecondary: '122, 74, 240',
    glowAlpha: 0.26,
    ring: { color: '#9CCBFF', cx: 1080, cy: 2200, r: 660 },
    screenW: 944,
    screenH: 2052,
  },
  {
    id: '06-themes-icons',
    source: '15-settings-dark.png',
    layout: 'icons-hero',
    eyebrow: '',
    headlineTop: 'Ten themes.',
    headlineAccent: 'All yours.',
    subtitle: 'Matching Home Screen icons, light and dark mode.',
    serifHeadline: false,
    accentTop: '#9CF2F5',
    accentBottom: '#4D8DFF',
    accentText: '#84B8FF',
    bgTop: '#151925',
    bgBottom: '#07080D',
    glowPrimary: '47, 107, 240',
    glowSecondary: '165, 125, 255',
    glowAlpha: 0.30,
    ring: { color: '#9CCBFF', cx: 603, cy: 420, r: 660 },
    screenW: 932,
    screenH: 2026,
  },
];

function buildDeviceHTML(slide, dataUri) {
  const bezelPad = 16;
  const framePad = 6;
  const screenRadius = Math.round(slide.screenW * 0.098);
  const bezelRadius = screenRadius + bezelPad;
  const outerRadius = bezelRadius + framePad;
  const outerW = slide.screenW + (bezelPad + framePad) * 2;
  const outerH = slide.screenH + (bezelPad + framePad) * 2;

  return `
  <div class="device-wrap" style="width:${outerW}px;height:${outerH}px;">
    <div class="btn btn-action"></div>
    <div class="btn btn-vol-up"></div>
    <div class="btn btn-vol-down"></div>
    <div class="btn btn-power"></div>
    <div class="device" style="width:${outerW}px;height:${outerH}px;border-radius:${outerRadius}px;padding:${framePad}px;">
      <div class="bezel" style="border-radius:${bezelRadius}px;padding:${bezelPad}px;">
        <div class="screen" style="width:${slide.screenW}px;height:${slide.screenH}px;border-radius:${screenRadius}px;">
          <img src="${dataUri}" alt="${slide.id}" style="width:${slide.screenW}px;height:${slide.screenH}px;">
        </div>
      </div>
    </div>
  </div>`;
}

function buildHeaderHTML(slide, iconUris) {
  const isLeft = slide.layout === 'editorial-left';
  const isIcons = slide.layout === 'icons-hero';
  const isBottom = slide.layout === 'caption-bottom';

  let topSlot = '';
  if (isIcons) {
    topSlot = `
      <div class="icon-strip">
        ${ICON_SHOWCASE.map((ic, idx) => `
          <div class="app-icon-tile ${ic.hero ? 'is-hero' : ''}" style="width:${ic.size}px;height:${ic.size}px;box-shadow:0 12px 30px ${ic.glow}, 0 2px 8px rgba(0,0,0,0.6);">
            <img src="${iconUris[idx]}" alt="">
          </div>
        `).join('')}
      </div>`;
  } else if (slide.showMark) {
    topSlot = `
      <div class="brand-row">
        ${dishMarkSVG(slide.accentTop, slide.accentBottom, 34)}
        <span>${slide.eyebrow}</span>
      </div>`;
  } else if (slide.eyebrow) {
    topSlot = `<div class="eyebrow-line">${slide.eyebrow}</div>`;
  }

  return `
    <div class="header ${isLeft ? 'align-left' : 'align-center'} ${isBottom ? 'is-bottom' : ''}">
      ${topSlot}
      <h1>
        <span class="h-plain">${slide.headlineTop}</span><br>
        <span class="h-accent">${slide.headlineAccent}</span>
      </h1>
      <p class="subtitle">${slide.subtitle}</p>
    </div>`;
}

function buildHTML(slide, dataUri, iconUris) {
  const headlineFont = slide.serifHeadline
    ? `'IBM Plex Serif', Georgia, serif`
    : `'Inter Variable', 'IBM Plex Sans', sans-serif`;
  const headlineWeight = slide.serifHeadline ? 600 : 760;
  const headlineSize = slide.serifHeadline ? '106px' : (slide.layout === 'icons-hero' ? '96px' : '104px');
  const headlineTracking = slide.serifHeadline ? '-0.028em' : '-0.04em';

  const phoneShadow = `0 54px 130px rgba(0, 0, 0, 0.82), 0 18px 46px rgba(0, 0, 0, 0.65), 0 0 160px rgba(${slide.glowPrimary}, 0.24)`;

  let contentHTML = '';
  if (slide.layout === 'caption-bottom') {
    contentHTML = `
      <div class="stage-top-device">
        ${buildDeviceHTML(slide, dataUri)}
      </div>
      ${buildHeaderHTML(slide, iconUris)}
    `;
  } else {
    contentHTML = `
      ${buildHeaderHTML(slide, iconUris)}
      <div class="stage-device ${slide.layout === 'oversized-bleed' ? 'is-bleed' : ''}">
        ${buildDeviceHTML(slide, dataUri)}
      </div>
    `;
  }

  const canvasPadTop =
    slide.layout === 'caption-bottom' ? 72 :
    slide.layout === 'icons-hero' ? 62 :
    slide.layout === 'oversized-bleed' ? 88 : 84;

  return `<!doctype html>
<html>
<head>
<meta charset="utf-8">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  html, body {
    width: ${WIDTH}px;
    height: ${HEIGHT}px;
    overflow: hidden;
    font-family: 'Inter Variable', 'IBM Plex Sans', sans-serif;
    -webkit-font-smoothing: antialiased;
    text-rendering: geometricPrecision;
  }
  .canvas {
    position: relative;
    width: ${WIDTH}px;
    height: ${HEIGHT}px;
    background: linear-gradient(180deg, ${slide.bgTop} 0%, ${slide.bgBottom} 100%);
    display: flex;
    flex-direction: column;
    align-items: center;
    padding-top: ${canvasPadTop}px;
    overflow: hidden;
  }
  .orbital-ring {
    position: absolute;
    inset: 0;
    width: ${WIDTH}px;
    height: ${HEIGHT}px;
    pointer-events: none;
    z-index: 0;
  }
  .glow-primary {
    position: absolute;
    top: ${slide.layout === 'caption-bottom' ? '1550px' : '-160px'};
    left: 50%;
    transform: translateX(-50%);
    width: 1320px;
    height: 1120px;
    background: radial-gradient(ellipse at center, rgba(${slide.glowPrimary}, ${slide.glowAlpha}) 0%, rgba(${slide.glowPrimary}, 0) 66%);
    pointer-events: none;
    z-index: 0;
  }
  .glow-body {
    position: absolute;
    top: ${slide.layout === 'caption-bottom' ? '260px' : '760px'};
    left: 50%;
    transform: translateX(-50%);
    width: 1360px;
    height: 1560px;
    background: radial-gradient(ellipse at center, rgba(${slide.glowPrimary}, ${(slide.glowAlpha * 0.82).toFixed(3)}) 0%, rgba(${slide.glowSecondary}, 0.08) 38%, rgba(${slide.glowPrimary}, 0) 68%);
    pointer-events: none;
    z-index: 0;
  }
  .header {
    position: relative;
    z-index: 2;
    width: 1020px;
    display: flex;
    flex-direction: column;
  }
  .header.align-center {
    align-items: center;
    text-align: center;
  }
  .header.align-left {
    align-items: flex-start;
    text-align: left;
    padding-left: 16px;
  }
  .header.is-bottom {
    margin-top: 46px;
  }
  .brand-row {
    display: inline-flex;
    align-items: center;
    gap: 13px;
    margin-bottom: 22px;
    color: ${slide.accentText};
    font-size: 27px;
    font-weight: 700;
    letter-spacing: 0.18em;
    text-transform: uppercase;
  }
  .eyebrow-line {
    font-size: 25px;
    font-weight: 680;
    letter-spacing: 0.16em;
    text-transform: uppercase;
    color: ${slide.accentText};
    margin-bottom: 18px;
    opacity: 0.92;
  }
  .icon-strip {
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 18px;
    margin-bottom: 22px;
  }
  .app-icon-tile {
    border-radius: 22%;
    overflow: hidden;
    border: 1.5px solid rgba(255, 255, 255, 0.16);
  }
  .app-icon-tile.is-hero {
    border: 2px solid rgba(156, 203, 255, 0.45);
  }
  .app-icon-tile img {
    display: block;
    width: 100%;
    height: 100%;
    object-fit: cover;
  }
  h1 {
    font-family: ${headlineFont};
    font-size: ${headlineSize};
    font-weight: ${headlineWeight};
    line-height: 1.01;
    letter-spacing: ${headlineTracking};
    margin-bottom: 20px;
  }
  .h-plain {
    color: #F7F9FC;
  }
  .h-accent {
    background: linear-gradient(180deg, ${slide.accentTop} 0%, ${slide.accentBottom} 100%);
    -webkit-background-clip: text;
    -webkit-text-fill-color: transparent;
  }
  .subtitle {
    font-size: 36px;
    font-weight: 460;
    line-height: 1.3;
    letter-spacing: -0.012em;
    color: rgba(232, 239, 252, 0.72);
    max-width: 960px;
  }
  .stage-device {
    position: relative;
    z-index: 2;
    margin-top: ${slide.layout === 'icons-hero' ? '40px' : '52px'};
  }
  .stage-device.is-bleed {
    margin-top: 48px;
  }
  .stage-top-device {
    position: relative;
    z-index: 2;
  }
  /* Precision Dark Titanium iPhone Pro frame */
  .device-wrap {
    position: relative;
  }
  .device {
    position: relative;
    background: linear-gradient(148deg, #626876 0%, #303540 20%, #1B1E25 52%, #444A57 84%, #252932 100%);
    box-shadow: ${phoneShadow}, inset 0 0 0 1.5px rgba(255, 255, 255, 0.19);
  }
  .bezel {
    width: 100%;
    height: 100%;
    background: #040507;
    box-shadow: inset 0 0 0 1.5px rgba(255, 255, 255, 0.06);
  }
  .screen {
    overflow: hidden;
    background: #000;
    position: relative;
  }
  .screen img {
    display: block;
    object-fit: cover;
  }
  .screen::after {
    content: '';
    position: absolute;
    inset: 0;
    border-radius: inherit;
    box-shadow: inset 0 0 0 1.5px rgba(255, 255, 255, 0.08);
    pointer-events: none;
  }
  /* Hardware buttons */
  .btn {
    position: absolute;
    background: linear-gradient(180deg, #525866 0%, #2B2F39 50%, #434955 100%);
  }
  .btn-action {
    left: -5px;
    top: 355px;
    width: 5px;
    height: 74px;
    border-radius: 3px 0 0 3px;
  }
  .btn-vol-up {
    left: -5px;
    top: 480px;
    width: 5px;
    height: 138px;
    border-radius: 3px 0 0 3px;
  }
  .btn-vol-down {
    left: -5px;
    top: 648px;
    width: 5px;
    height: 138px;
    border-radius: 3px 0 0 3px;
  }
  .btn-power {
    right: -5px;
    top: 530px;
    width: 5px;
    height: 214px;
    border-radius: 0 3px 3px 0;
  }
</style>
</head>
<body>
  <div class="canvas">
    ${orbitalRingSVG(slide.ring.color, slide.ring.cx, slide.ring.cy, slide.ring.r)}
    <div class="glow-primary"></div>
    <div class="glow-body"></div>
    ${contentHTML}
  </div>
</body>
</html>`;
}

const iconUris = ICON_SHOWCASE.map(ic => readDataUri(path.join(assetsDir, ic.file)));

fs.mkdirSync(outputDir, { recursive: true });
const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'satellite-appstore-'));

try {
  for (const slide of SLIDES) {
    const srcPath = path.join(inputDir, slide.source);
    if (!fs.existsSync(srcPath)) {
      throw new Error(`Missing source screenshot: ${srcPath}`);
    }
    const dataUri = readDataUri(srcPath);
    const htmlPath = path.join(tmpDir, `${slide.id}.html`);
    const outPath = path.join(outputDir, `${slide.id}.png`);
    fs.writeFileSync(htmlPath, buildHTML(slide, dataUri, iconUris), 'utf8');

    execFileSync(chromeBin, [
      '--headless=new',
      '--disable-gpu',
      '--no-sandbox',
      '--hide-scrollbars',
      `--window-size=${WIDTH},${HEIGHT}`,
      '--force-device-scale-factor=1',
      `--screenshot=${outPath}`,
      `file://${htmlPath}`,
    ], { stdio: 'pipe' });

    console.log(`Rendered ${outPath}`);
  }
} finally {
  fs.rmSync(tmpDir, { recursive: true, force: true });
}
