// Contact sheet for the proportion variants: node design/logo-options/proportions/render.js
const { chromium } = require('playwright'); const fs = require('fs'); const path = require('path');
const d = __dirname; const vs = JSON.parse(fs.readFileSync(path.join(d, 'variants.json'), 'utf8'));
const orbit = fs.readFileSync('/home/user/tom-landy/warhound_1.0/design/logo-template.svg', 'utf8').replaceAll('{{TOP}}', '#FFB25C').replaceAll('{{BOTTOM}}', '#F2551D');
let n = 0;
const uniq = (svg) => { n += 1; return svg.replace(/id="(bg|fg|glow)"/g, `id="$1${n}"`).replace(/url\(#(bg|fg|glow)\)/g, `url(#$1${n})`); };
const blue = (svg) => svg.replaceAll('{{TOP}}', '#9CCBFF').replaceAll('{{BOTTOM}}', '#2F6BF0');
(async () => {
  const b = await chromium.launch(); const p = await b.newPage({ viewport: { width: 1024, height: 1024 } });
  for (const v of vs) {   // 1024 PNGs, for measuring
    await p.setContent(`<body style="margin:0">${blue(fs.readFileSync(path.join(d, v.id + '.svg'), 'utf8'))}</body>`);
    await p.screenshot({ path: path.join(d, v.id + '.png') });
  }
  const cell = (svg, label, note, nums, ref) => `<div class="cell${ref ? ' ref' : ''}"><div class="big">${uniq(svg)}</div>
    <div class="row"><div class="s60">${uniq(svg)}</div><div class="s40">${uniq(svg)}</div><div class="home">${uniq(orbit)}</div><div class="s60">${uniq(svg)}</div></div>
    <div class="name">${label}</div><div class="nums">${nums}</div><div class="note">${note}</div></div>`;
  const html = `<!doctype html><html><head><style>
    body{margin:0;padding:26px;background:#f2f2f7;font:15px -apple-system,system-ui,Helvetica,sans-serif;color:#1c1c1e}
    h1{font-size:20px;margin:0 0 4px} p.sub{margin:0 0 18px;color:#6c6c70;font-size:13px}
    .grid{display:grid;grid-template-columns:repeat(5,228px);gap:26px 22px}
    svg{display:block;width:100%;height:100%}
    .big{width:180px;height:180px;border-radius:40px;overflow:hidden;box-shadow:0 6px 18px rgba(0,0,0,.18)}
    .row{display:flex;gap:8px;margin:12px 0 8px;align-items:flex-end}
    .s60,.home{width:52px;height:52px;border-radius:12px;overflow:hidden}.s40{width:36px;height:36px;border-radius:8px;overflow:hidden}
    .name{font-weight:600}.nums{font:12px ui-monospace,Menlo,monospace;color:#3a3a3c;margin-top:2px}
    .note{color:#6c6c70;font-size:13px;line-height:1.35;margin-top:3px;width:215px}
    .ref .big{outline:3px solid #c7c7cc;outline-offset:4px}
  </style></head><body><h1>Satellite dish: proportion options</h1>
  <p class="sub">Same design throughout; only size, line weight and knob size change. Small row: 60 px, 40 px, then beside Orbit as on a Home Screen.</p>
  <div class="grid">${vs.map(v => cell(blue(fs.readFileSync(path.join(d, v.id + '.svg'), 'utf8')), v.label, v.note,
    `span ${v.span}% · dish ${v.dish} · arm ${v.arm} · knob ${v.knob}`, v.id === 'orig' || v.id === 'now')).join('\n')}</div></body></html>`;
  fs.writeFileSync(path.join(d, 'sheet.html'), html);
  await p.setViewportSize({ width: 1270, height: 900 }); await p.goto('file://' + path.join(d, 'sheet.html')); await p.waitForTimeout(300);
  await p.screenshot({ path: path.join(d, 'sheet.png'), fullPage: true }); await b.close();
})();
