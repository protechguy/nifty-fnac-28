// Renders a README.md roughly the way GitHub's repo page does, then screenshots it
// in light and dark mode. Usage: node render.mjs <variantDir> <outPrefix>
// The variant dir holds README.md plus any assets it references by relative path.
import fs from 'node:fs';
import path from 'node:path';
import MarkdownIt from 'markdown-it';
import alerts from 'markdown-it-github-alerts';
import anchor from 'markdown-it-anchor';
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const [dir, out] = process.argv.slice(2);
const here = path.dirname(new URL(import.meta.url).pathname);
const md = new MarkdownIt({ html: true, linkify: true });
md.use(alerts);
// GitHub slugs keep emoji-stripped text with a leading dash for emoji headings.
md.use(anchor, { slugify: s => s.trim().toLowerCase().replace(/[^\p{L}\p{N}\s-]/gu, '').replace(/\s/g, '-') });

// Fenced mermaid blocks become <pre class="mermaid"> like GitHub's client-side renderer.
const defaultFence = md.renderer.rules.fence;
md.renderer.rules.fence = (tokens, idx, opts, env, self) => {
  const t = tokens[idx];
  if (t.info.trim() === 'mermaid') return `<pre class="mermaid">${md.utils.escapeHtml(t.content)}</pre>`;
  return defaultFence(tokens, idx, opts, env, self);
};

const body = md.render(fs.readFileSync(path.join(dir, 'README.md'), 'utf8'));
const css = ['gh-md.css', 'node_modules/markdown-it-github-alerts/styles/github-base.css',
  'node_modules/markdown-it-github-alerts/styles/github-colors-light.css',
  'node_modules/markdown-it-github-alerts/styles/github-colors-dark-media.css']
  .map(f => fs.readFileSync(path.join(here, f), 'utf8')).join('\n');

const html = `<!doctype html><html><head><meta charset="utf-8"><base href="file://${path.resolve(dir)}/">
<style>${css}
body{margin:0;background:#fff} @media (prefers-color-scheme:dark){body{background:#0d1117}}
.frame{max-width:880px;margin:24px auto;border:1px solid #d0d7de;border-radius:6px;overflow:hidden}
.bar{font:600 14px -apple-system,Segoe UI,Helvetica,Arial,sans-serif;padding:12px 16px;border-bottom:1px solid #d0d7de;color:#1f2328;background:#f6f8fa}
@media (prefers-color-scheme:dark){.frame,.bar{border-color:#30363d}.bar{color:#e6edf3;background:#161b22}}
.markdown-body{padding:32px} pre.mermaid{background:transparent!important;text-align:center}
</style></head><body><div class="frame"><div class="bar">📄 README.md</div>
<article class="markdown-body">${body}</article></div>
<script src="file://${here}/mermaid.min.js"></script></body></html>`;
const htmlPath = path.join(here, `${out}.html`);
fs.writeFileSync(htmlPath, html);

const browser = await chromium.launch();
for (const scheme of ['light', 'dark']) {
  const page = await browser.newPage({ viewport: { width: 940, height: 900 }, colorScheme: scheme, deviceScaleFactor: 2 });
  await page.goto('file://' + htmlPath, { waitUntil: 'load', timeout: 60000 }).catch(e => console.error(e.message));
  await page.evaluate(async (dark) => {
    if (window.mermaid) { mermaid.initialize({ startOnLoad: false, theme: dark ? 'dark' : 'default' }); await mermaid.run(); }
  }, scheme === 'dark');
  // Open every <details> so the screenshot shows the full page.
  await page.evaluate(() => document.querySelectorAll('details').forEach(d => d.open = true));
  await page.waitForTimeout(2500);
  await page.screenshot({ path: path.join(here, `${out}-${scheme}.png`), fullPage: true });
  // Also a crop of the first screen: what a visitor sees before scrolling.
  await page.screenshot({ path: path.join(here, `${out}-${scheme}-top.png`), clip: { x: 0, y: 0, width: 940, height: 900 } });
  await page.close();
}
await browser.close();
console.log('rendered', out);
