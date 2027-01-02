// Renders the icon drawn by draw-bird.py and packs it as AppIcon.icns. Needs Python 3 and Playwright.
// Usage: node design/make-icon.js
const { chromium } = require('playwright');
const { execFileSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const draw = kind => execFileSync('python3', [path.join(__dirname, 'draw-bird.py'), kind], { encoding: 'utf8' });
// Apple's name for each size. The smallest use the plain bird, because fine feathers blur there.
const sizes = { icp4: 16, icp5: 32, ic11: 32, ic12: 64, ic07: 128, ic13: 256, ic08: 256, ic14: 512, ic09: 512, ic10: 1024 };

(async () => {
  const detailed = draw('icon'), plain = draw('tiny');
  fs.writeFileSync(path.join(__dirname, 'AppIcon.svg'), detailed);
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const chunks = [];
  for (const [name, size] of Object.entries(sizes)) {
    await page.setViewportSize({ width: size, height: size });
    const svg = Buffer.from(size <= 64 ? plain : detailed).toString('base64');
    await page.setContent(`<body style="margin:0"><img style="display:block" width="${size}" src="data:image/svg+xml;base64,${svg}">`);
    const png = await page.screenshot({ omitBackground: true });
    const head = Buffer.alloc(8);
    head.write(name, 0, 'latin1');
    head.writeUInt32BE(png.length + 8, 4);
    chunks.push(head, png);
  }
  await browser.close();
  const body = Buffer.concat(chunks), head = Buffer.alloc(8);
  head.write('icns', 0, 'latin1');
  head.writeUInt32BE(body.length + 8, 4);
  fs.writeFileSync(path.join(__dirname, 'AppIcon.icns'), Buffer.concat([head, body]));
})();
