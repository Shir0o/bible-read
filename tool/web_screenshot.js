#!/usr/bin/env node
// Screenshots of the website with made-up data (tool/web_preview.dart).
//   node tool/web_screenshot.js OUT.png [URL] [WIDTH] [options]
// URL is the page and scenario, e.g. "/circle?as=caller&lang=es" (default "/"); the scenarios are
// listed in tool/web_preview.dart; an invite is "/f/#c=K7M4QD". WIDTH: 1440 laptop (default), 834 tablet, 390 phone.
//   --build            compile the preview first (~2 min); needed after every code change
//   --click "Label"    click a button by its accessible name; repeat to go deeper: --click A --click B
//   --full, --dark     a window 2000px tall; dark mode
//   --check-in         stay on the check-in that opens by itself on Today (otherwise it is closed)
//   --date 2026-11-12T07:00   the clock the page sees (this is the default, as in the mockup)
// Prints console errors and any request that leaves this machine. The build lives in build/web_preview.
const { execFileSync, execSync } = require('child_process');
const fs = require('fs');
const http = require('http');
const path = require('path');
const { parseArgs } = require('util');

function loadPlaywright() {
  try {
    return require('playwright');
  } catch {
    return require(path.join(execSync('npm root -g').toString().trim(), 'playwright'));
  }
}

const root = path.join(__dirname, '..', 'build', 'web_preview');
const { values: options, positionals } = parseArgs({
  allowPositionals: true,
  options: {
    build: { type: 'boolean' },
    click: { type: 'string', multiple: true, default: [] },
    full: { type: 'boolean' },
    dark: { type: 'boolean' },
    'check-in': { type: 'boolean' },
    date: { type: 'string', default: '2026-11-12T07:00' },
  },
});
const [out, url = '/', width = '1440'] = positionals;
if (!out) {
  console.error('usage: node tool/web_screenshot.js OUT.png [URL] [WIDTH] [options]');
  process.exit(2);
}

if (options.build) {
  // Debug, because the Firestore fake only registers itself with asserts on.
  execFileSync(
    'flutter',
    ['build', 'web', '--debug', '--no-web-resources-cdn', '--no-wasm-dry-run',
      '-t', 'tool/web_preview.dart', '-o', root],
    { cwd: path.join(__dirname, '..'), stdio: 'inherit' },
  );
}

const types = {
  '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json',
  '.wasm': 'application/wasm', '.png': 'image/png', '.svg': 'image/svg+xml',
};
// Like Firebase Hosting: unknown paths outside the file folders get index.html.
const server = http.createServer((request, response) => {
  const { pathname } = new URL(request.url, 'http://localhost');
  let file = path.join(root, path.normalize(decodeURIComponent(pathname)));
  if (!fs.existsSync(file) || fs.statSync(file).isDirectory()) {
    if (/^\/(assets|canvaskit|fonts|icons)\//.test(pathname)) {
      response.writeHead(404).end();
      return;
    }
    file = path.join(root, 'index.html');
  }
  response.writeHead(200, {
    'Content-Type': types[path.extname(file)] ?? 'application/octet-stream',
  });
  fs.createReadStream(file).pipe(response);
});

(async () => {
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const origin = `http://127.0.0.1:${server.address().port}`;
  const browser = await loadPlaywright().chromium.launch();
  try {
    const phone = Number(width) < 600;
    const height = options.full ? 2000 : phone ? 844 : Number(width) < 1100 ? 1194 : 900;
    const page = await browser.newPage({
      viewport: { width: Number(width), height },
      colorScheme: options.dark ? 'dark' : 'light',
      locale: 'en-US',
      reducedMotion: 'reduce',
    });
    await page.clock.install({ time: new Date(options.date) });
    page.on('console', (m) => m.type() === 'error' && console.log('console:', m.text()));
    page.on('pageerror', (e) => console.log('page error:', e.message));
    page.on('request', (r) => {
      if (!/^(blob:|data:)/.test(r.url()) && !r.url().startsWith(origin)) {
        console.log('outside request:', r.url());
      }
    });

    await page.goto(origin + url);
    await page.waitForSelector('flt-semantics', { state: 'attached', timeout: 60000 });
    // Skeletons stay for at least a second.
    await page.waitForTimeout(4000);
    const query = new URL(url, origin).searchParams;
    const checkInOpen = await page.evaluate(() => window.location.pathname === '/')
      && query.get('as') !== 'out' && query.get('read') !== '1';
    if (checkInOpen && !options['check-in']) {
      await page.goBack({ waitUntil: 'commit' }).catch(() => {});
      await page.waitForTimeout(1500);
    }
    for (const label of options.click) {
      const button = page.getByRole('button', { name: label }).or(page.getByLabel(label)).first();
      const box = await button.boundingBox({ timeout: 10000 });
      await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
      await page.waitForTimeout(2500);
    }
    await page.screenshot({ path: out });
    console.log(`${out}  (${await page.evaluate(() => window.location.pathname)})`);
  } finally {
    await browser.close();
    server.close();
  }
})().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
