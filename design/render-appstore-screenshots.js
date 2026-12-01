#!/usr/bin/env node
// Renders framed 1206x2622 App Store marketing screenshots (PNG, RGB, no alpha)
// from full-resolution iPhone Pro simulator captures.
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

const inputDir = process.argv[2] || path.join(__dirname, '..', 'build', 'screenshots-full');
const outputDir = process.argv[3] || path.join(__dirname, '..', 'docs', 'appstore-screenshots');
const chromeBin = process.env.CHROME_BIN || '/usr/bin/google-chrome';

const WIDTH = 1206;
const HEIGHT = 2622;

const dishMarkSVG = (top, bottom) => `
<svg width="26" height="26" viewBox="0 0 1024 1024" fill="none" xmlns="http://www.w3.org/2000/svg" style="display:block">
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

const SLIDES = [
  {
    id: '01-reader-dark',
    source: '1-reader.png',
    mode: 'dark',
    eyebrow: 'SATELLITE',
    showMark: true,
    headline: ['Read without', 'the noise.'],
    subtitle: 'One article at a time. Swipe for the next.',
    serifHeadline: false,
    accentTop: '#9CCBFF',
    accentBottom: '#2F6BF0',
    accentText: '#7AB0FF',
    bgTop: '#1A1E29',
    bgBottom: '#090B0F',
    glowColor: '47, 107, 240',
    glowAlpha: 0.28,
  },
  {
    id: '02-reader-serif',
    source: '7-serif-violet.png',
    mode: 'light',
    eyebrow: 'TYPOGRAPHY',
    showMark: false,
    headline: ['Built for', 'long reads.'],
    subtitle: 'Light or dark. Sans or serif. Eight text sizes.',
    serifHeadline: true,
    accentTop: '#D3B5FF',
    accentBottom: '#7A4AF0',
    accentText: '#7546E0',
    bgTop: '#F8F6F2',
    bgBottom: '#EAE6F2',
    glowColor: '122, 74, 240',
    glowAlpha: 0.15,
  },
  {
    id: '03-sources-grid',
    source: '5-sources.png',
    mode: 'dark',
    eyebrow: 'YOUR SOURCES',
    showMark: false,
    headline: ['Every site,', 'at a glance.'],
    subtitle: 'RSS, Atom, and JSON feeds. No account needed.',
    serifHeadline: false,
    accentTop: '#9CCBFF',
    accentBottom: '#2F6BF0',
    accentText: '#7AB0FF',
    bgTop: '#181E28',
    bgBottom: '#090B0F',
    glowColor: '47, 107, 240',
    glowAlpha: 0.25,
  },
  {
    id: '04-starter-feeds',
    source: '14-discover-light.png',
    mode: 'light',
    eyebrow: 'STARTER FEEDS',
    showMark: false,
    headline: ['Start reading', 'in seconds.'],
    subtitle: 'Follow curated feeds in one tap, or paste any URL.',
    serifHeadline: false,
    accentTop: '#9CCBFF',
    accentBottom: '#2F6BF0',
    accentText: '#2864D8',
    bgTop: '#F5F7FB',
    bgBottom: '#E3EAF6',
    glowColor: '47, 107, 240',
    glowAlpha: 0.14,
  },
  {
    id: '05-article-list',
    source: '10-list.png',
    mode: 'dark',
    eyebrow: 'ARTICLE LIST',
    showMark: false,
    headline: ['Scan, search,', 'and jump in.'],
    subtitle: 'Filter unread posts, search fast, or save for later.',
    serifHeadline: false,
    accentTop: '#9CCBFF',
    accentBottom: '#2F6BF0',
    accentText: '#7AB0FF',
    bgTop: '#161C28',
    bgBottom: '#080A0F',
    glowColor: '47, 107, 240',
    glowAlpha: 0.24,
  },
  {
    id: '06-themes-icons',
    source: '6-settings.png',
    mode: 'light',
    eyebrow: 'THEMES & ICONS',
    showMark: false,
    headline: ['Ten themes.', 'All yours.'],
    subtitle: 'Matching app icons, plus light and dark mode.',
    serifHeadline: false,
    accentTop: '#86ECF0',
    accentBottom: '#1497B0',
    accentText: '#007B8C',
    bgTop: '#F3F8F9',
    bgBottom: '#DFEDF0',
    glowColor: '20, 151, 176',
    glowAlpha: 0.16,
  },
];

function buildHTML(slide, dataUri) {
  const isDark = slide.mode === 'dark';
  const titleColor = isDark ? '#F7F8FA' : '#111318';
  const subtitleColor = isDark ? 'rgba(235, 240, 250, 0.68)' : 'rgba(17, 19, 24, 0.62)';
  const pillBg = isDark ? 'rgba(255, 255, 255, 0.06)' : 'rgba(17, 19, 24, 0.055)';
  const pillBorder = isDark ? 'rgba(255, 255, 255, 0.10)' : 'rgba(17, 19, 24, 0.08)';

  // Titanium chassis colours tailored to dark vs light stage
  const frameOuter = isDark
    ? 'linear-gradient(145deg, #575C68 0%, #2C3038 22%, #1E2128 55%, #3D424D 85%, #23262E 100%)'
    : 'linear-gradient(145deg, #D9DCE2 0%, #AEB3BE 24%, #8E94A0 52%, #C7CBD3 84%, #9AA0AC 100%)';
  const frameRing = isDark ? 'rgba(255,255,255,0.16)' : 'rgba(255,255,255,0.75)';
  const btnFill = isDark
    ? 'linear-gradient(180deg, #4B505C 0%, #2B2F37 50%, #3E434E 100%)'
    : 'linear-gradient(180deg, #C8CCD4 0%, #999FAA 50%, #B7BCC6 100%)';
  const phoneShadow = isDark
    ? `0 52px 120px rgba(0, 0, 0, 0.72), 0 18px 44px rgba(0, 0, 0, 0.55), 0 0 140px rgba(${slide.glowColor}, 0.18)`
    : `0 44px 100px rgba(15, 20, 35, 0.18), 0 14px 36px rgba(15, 20, 35, 0.11), 0 0 120px rgba(${slide.glowColor}, 0.12)`;

  const headlineFont = slide.serifHeadline
    ? `'IBM Plex Serif', Georgia, serif`
    : `'Inter Variable', 'IBM Plex Sans', sans-serif`;
  const headlineWeight = slide.serifHeadline ? 600 : 750;
  const headlineSize = slide.serifHeadline ? '96px' : '94px';
  const headlineTracking = slide.serifHeadline ? '-0.025em' : '-0.036em';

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
    padding-top: 96px;
  }
  /* Ambient radial glow inspired by Warhound icon system */
  .glow-top {
    position: absolute;
    top: -180px;
    left: 50%;
    transform: translateX(-50%);
    width: 1180px;
    height: 920px;
    background: radial-gradient(ellipse at center, rgba(${slide.glowColor}, ${slide.glowAlpha}) 0%, rgba(${slide.glowColor}, 0) 68%);
    pointer-events: none;
  }
  .glow-mid {
    position: absolute;
    top: 680px;
    left: 50%;
    transform: translateX(-50%);
    width: 1320px;
    height: 1480px;
    background: radial-gradient(ellipse at center, rgba(${slide.glowColor}, ${(slide.glowAlpha * 0.85).toFixed(3)}) 0%, rgba(${slide.glowColor}, 0) 66%);
    pointer-events: none;
  }
  .header {
    position: relative;
    z-index: 2;
    display: flex;
    flex-direction: column;
    align-items: center;
    text-align: center;
    width: 1040px;
  }
  .eyebrow {
    display: inline-flex;
    align-items: center;
    gap: 10px;
    padding: 10px 22px;
    border-radius: 999px;
    background: ${pillBg};
    border: 1.5px solid ${pillBorder};
    color: ${slide.accentText};
    font-size: 25px;
    font-weight: 680;
    letter-spacing: 0.14em;
    text-transform: uppercase;
    margin-bottom: 28px;
  }
  h1 {
    font-family: ${headlineFont};
    font-size: ${headlineSize};
    font-weight: ${headlineWeight};
    line-height: 1.03;
    letter-spacing: ${headlineTracking};
    color: ${titleColor};
    margin-bottom: 24px;
  }
  .subtitle {
    font-size: 37px;
    font-weight: 460;
    line-height: 1.32;
    letter-spacing: -0.012em;
    color: ${subtitleColor};
    max-width: 920px;
  }
  /* Precision iPhone Pro titanium hardware frame */
  .device-wrap {
    position: relative;
    z-index: 2;
    margin-top: 62px;
    width: 944px;
    height: 1996px;
  }
  .device {
    position: relative;
    width: 944px;
    height: 1996px;
    border-radius: 112px;
    padding: 7px;
    background: ${frameOuter};
    box-shadow: ${phoneShadow}, inset 0 0 0 1.5px ${frameRing};
  }
  .bezel {
    width: 100%;
    height: 100%;
    border-radius: 105px;
    background: #050507;
    padding: 17px;
    box-shadow: inset 0 0 0 1.5px rgba(255, 255, 255, 0.06);
  }
  .screen {
    width: 896px;
    height: 1948px;
    border-radius: 88px;
    overflow: hidden;
    background: #000;
    position: relative;
  }
  .screen img {
    display: block;
    width: 896px;
    height: 1948px;
    object-fit: cover;
  }
  /* Subtle inner glass edge */
  .screen::after {
    content: '';
    position: absolute;
    inset: 0;
    border-radius: 88px;
    box-shadow: inset 0 0 0 1.5px rgba(255, 255, 255, 0.08);
    pointer-events: none;
  }
  /* Hardware side buttons */
  .btn {
    position: absolute;
    background: ${btnFill};
  }
  .btn-action {
    left: -5px;
    top: 345px;
    width: 5px;
    height: 70px;
    border-radius: 3px 0 0 3px;
  }
  .btn-vol-up {
    left: -5px;
    top: 465px;
    width: 5px;
    height: 132px;
    border-radius: 3px 0 0 3px;
  }
  .btn-vol-down {
    left: -5px;
    top: 628px;
    width: 5px;
    height: 132px;
    border-radius: 3px 0 0 3px;
  }
  .btn-power {
    right: -5px;
    top: 515px;
    width: 5px;
    height: 205px;
    border-radius: 0 3px 3px 0;
  }
</style>
</head>
<body>
  <div class="canvas">
    <div class="glow-top"></div>
    <div class="glow-mid"></div>
    <div class="header">
      <div class="eyebrow">
        ${slide.showMark ? dishMarkSVG(slide.accentTop, slide.accentBottom) : ''}
        <span>${slide.eyebrow}</span>
      </div>
      <h1>${slide.headline.join('<br>')}</h1>
      <p class="subtitle">${slide.subtitle}</p>
    </div>
    <div class="device-wrap">
      <div class="btn btn-action"></div>
      <div class="btn btn-vol-up"></div>
      <div class="btn btn-vol-down"></div>
      <div class="btn btn-power"></div>
      <div class="device">
        <div class="bezel">
          <div class="screen">
            <img src="${dataUri}" alt="${slide.id}">
          </div>
        </div>
      </div>
    </div>
  </div>
</body>
</html>`;
}

fs.mkdirSync(outputDir, { recursive: true });
const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'satellite-appstore-'));

try {
  for (const slide of SLIDES) {
    const srcPath = path.join(inputDir, slide.source);
    if (!fs.existsSync(srcPath)) {
      throw new Error(`Missing source screenshot: ${srcPath}`);
    }
    const base64 = fs.readFileSync(srcPath).toString('base64');
    const dataUri = `data:image/png;base64,${base64}`;
    const htmlPath = path.join(tmpDir, `${slide.id}.html`);
    const outPath = path.join(outputDir, `${slide.id}.png`);
    fs.writeFileSync(htmlPath, buildHTML(slide, dataUri), 'utf8');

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
