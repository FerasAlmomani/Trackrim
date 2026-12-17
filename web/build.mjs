#!/usr/bin/env node
// Trackrim static site generator. No dependencies.
// Content lives in web/content/*.json. Run:  node web/build.mjs
// Output goes to site/. The public URL comes from SITE_URL, or from Netlify's URL variable.
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const out = path.resolve(here, '..', 'site');
const read = (p) => fs.readFileSync(p, 'utf8');
const site = JSON.parse(read(path.join(here, 'content', 'site.json')));
const pagesDir = path.join(here, 'content', 'pages');
const pages = fs.readdirSync(pagesDir).filter((f) => f.endsWith('.json')).map((f) => JSON.parse(read(path.join(pagesDir, f))));
const SITE_URL = (process.env.SITE_URL || process.env.URL || site.siteUrl || '').replace(/\/+$/, '');

// ---------- helpers ----------
const esc = (s) => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;');
const vars = {
  version: site.version, release: site.releases, repo: site.repo, issues: site.issues,
  author: site.author.name, role: site.author.role.toLowerCase(), name: site.name,
};
const sub = (s) => String(s).replace(/\{(\w+)\}/g, (m, k) => (k in vars ? vars[k] : m));
const inline = (s) => esc(sub(s))
  .replace(/\*\*([^*]+)\*\*/g, '<strong>$1</strong>')
  .replace(/`([^`]+)`/g, '<code>$1</code>')
  .replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (m, t, u) => `<a href="${u}">${t}</a>`);
const plain = (s) => sub(s).replace(/\*\*([^*]+)\*\*/g, '$1').replace(/`([^`]+)`/g, '$1').replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, '$1');
const href = (h) => ({ release: site.releases, repo: site.repo, issues: site.issues }[h] || h);
const abs = (p) => (SITE_URL ? SITE_URL + p : p);
const pagePath = (p) => (p.slug ? `/${p.slug}/` : '/');
const hash = (file) => crypto.createHash('sha1').update(fs.readFileSync(file)).digest('hex').slice(0, 8);

const ICON = {
  light: '<svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/></svg>',
  dark: '<svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 12.8A9 9 0 1 1 11.2 3a7 7 0 0 0 9.8 9.8z"/></svg>',
  system: '<svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="3" y="4" width="18" height="12" rx="2"/><path d="M8 20h8M12 16v4"/></svg>',
};
const modeToggle = () => `<div class="mode" role="group" aria-label="Appearance">${[['light', 'Light'], ['system', 'Match device'], ['dark', 'Dark']]
  .map(([m, l]) => `<button type="button" data-mode-pick="${m}" aria-pressed="false" aria-label="${l}" title="${l}">${ICON[m]}</button>`).join('')}</div>`;

const padHTML = (extra = '', on = '') => `<div class="pad3d">
  <div class="slab"></div><div class="glass-top"></div>
  <i class="edge e-right${on}"></i><i class="edge e-left${on}"></i><i class="edge e-top${on}"></i><i class="edge e-bottom${on}"></i>${extra}
</div>`;

const more = (m) => (m ? `<p class="more"><a href="${href(m.href)}">${esc(m.label)} <span aria-hidden="true">→</span></a></p>` : '');
const heading = (t) => (t ? `<h2 class="title">${inline(t)}</h2>` : '');
const section = (inner, cls = '') => `<section class="block ${cls}"><div class="wrap">${inner}</div></section>`;

// ---------- blocks ----------
let faqShown = [];
const blocks = {
  hero: (b) => `<div class="wrap hero">
    <div>
      <p class="eyebrow">${inline(b.eyebrow)}</p>
      <h1>${inline(b.heading)}</h1>
      <p class="lede">${inline(b.lede)}</p>
      <div class="cta">
        <a class="btn" href="${href(b.primary.href)}">${esc(b.primary.label)}</a>
        <a class="btn ghost" href="${href(b.secondary.href)}">${esc(b.secondary.label)}</a>
      </div>
      <p class="fine">${inline(b.fine)}</p>
    </div>
    <div class="hero-pad" aria-hidden="true">${padHTML('', ' on')}</div>
  </div>`,

  definition: (b) => `<div class="wrap def-wrap"><p class="def">${inline(b.text)}</p></div>`,

  story: () => `<section id="story" class="story" aria-label="How the four edges work">
    <div class="stage">
      <div class="scene" aria-hidden="true">${padHTML('<span class="finger"></span>')}</div>
      <div class="steps">${site.gestures.map((g, i) => `
        <article class="step${i === 0 ? ' active' : ''}" data-edge="${g.edge}">
          <p class="eyebrow"><b></b>${esc(g.label)}</p>
          <h2>${esc(g.title)}</h2>
          <p>${inline(g.story)}</p>
          <div class="meter"><i></i></div>
        </article>`).join('')}
      </div>
      <span class="progress" aria-hidden="true">1 / ${site.gestures.length}</span>
    </div>
  </section>`,

  playground: (b) => {
    const g = Object.fromEntries(site.gestures.map((x) => [x.edge, x]));
    const ro = (e, v) => `<div class="ro" data-ro="${e}" data-edge="${e}"><span>${esc(g[e].title)}</span><div class="meter"><i></i></div><b>${v}</b></div>`;
    return section(`${heading(b.heading)}<p class="sub">${inline(b.intro)}</p>
    <div class="play" id="playground">
      <div class="padflat" role="group" aria-label="Interactive trackpad demo">
        <div class="zone t" data-edge="top" tabindex="0" role="button" aria-label="Top edge: slide to seek, tap to play or pause"><i></i></div>
        <div class="zone b" data-edge="bottom" tabindex="0" role="slider" aria-label="Bottom edge: keyboard light" aria-valuemin="0" aria-valuemax="100"><i></i></div>
        <div class="zone l" data-edge="left" tabindex="0" role="slider" aria-label="Left edge: brightness" aria-valuemin="0" aria-valuemax="100"><i></i></div>
        <div class="zone r" data-edge="right" tabindex="0" role="slider" aria-label="Right edge: volume" aria-valuemin="0" aria-valuemax="100"><i></i></div>
        <div class="hint">Drag along an edge</div>
        <div class="hud" aria-hidden="true"><span class="ico">VOL</span><span class="bar"><i></i></span></div>
      </div>
      <div class="readouts" aria-live="polite">${ro('right', '55%')}${ro('left', '70%')}${ro('bottom', '30%')}${ro('top', 'pause')}</div>
    </div>`).replace('<section class="block ">', '<section id="playground-section" class="block">');
  },

  cards: (b) => section(`${heading(b.heading)}${b.intro ? `<p class="sub">${inline(b.intro)}</p>` : ''}
    <div class="cols">${b.items.map((i) => `<div><h3>${esc(i.title)}</h3><p>${inline(i.text)}</p></div>`).join('')}</div>${more(b.more)}`),

  gestures: (b) => section(`${heading(b.heading)}
    <div class="cols gestures">${site.gestures.map((g) => `<div class="gcard" data-edge="${g.edge}">
      <p class="eyebrow"><b></b>${esc(g.label)}</p><h3>${esc(g.title)}</h3>
      <p>${inline(g.slide)}</p><p>${inline(g.tap)}</p><p class="tech">${esc(g.tech)}</p></div>`).join('')}</div>`),

  table: (b) => section(`${heading(b.heading)}${b.intro ? `<p class="sub">${inline(b.intro)}</p>` : ''}
    <table><thead><tr>${b.columns.map((c) => `<th scope="col">${esc(c)}</th>`).join('')}</tr></thead>
    <tbody>${b.rows.map((r) => `<tr>${r.map((c, i) => (i === 0 ? `<th scope="row">${inline(c)}</th>` : `<td data-label="${esc(b.columns[i])}">${inline(c)}</td>`)).join('')}</tr>`).join('')}</tbody></table>
    ${b.note ? `<p class="sub note">${inline(b.note)}</p>` : ''}${more(b.more)}`),

  text: (b) => section(`${heading(b.heading)}${b.paragraphs.map((p) => `<p class="prose">${inline(p)}</p>`).join('')}`),

  list: (b) => section(`${heading(b.heading)}<ul class="checks">${b.items.map((i) => `<li>${inline(i)}</li>`).join('')}</ul>`),

  steps: (b) => section(`${heading(b.heading)}<ol class="install">${b.items.map((i) => `<li>${inline(i)}</li>`).join('')}</ol>${more(b.more)}`),

  themes: (b) => section(`${heading(b.heading)}<p class="sub">${inline(b.intro)}</p>
    <div class="themes" role="group" aria-label="Colour theme">${site.themes.map((t) => `<button type="button" data-theme-pick="${t.id}" aria-pressed="false">${t.colors.map(() => '<s></s>').join('')}${esc(t.name)}</button>`).join('')}</div>`),

  faq: (b) => {
    const items = b.limit ? site.faq.slice(0, b.limit) : site.faq;
    faqShown = items;
    return section(`${heading(b.heading)}<div class="faq-list">${items.map((f) => `<details><summary>${esc(f.q)}</summary><p>${inline(f.a)}</p></details>`).join('')}</div>${more(b.more)}`);
  },

  cta: (b) => section(`<div class="cta-card"><h2 class="title">${inline(b.heading)}</h2><p class="sub">${inline(b.text)}</p><a class="btn" href="${href(b.button.href)}">${esc(b.button.label)}</a></div>`),

  changelog: () => section(site.changelog.map((c) => `<article class="cl"><h2 class="title">Version ${esc(c.version)} <time datetime="${c.date}">${c.date}</time></h2><ul class="checks">${c.items.map((i) => `<li>${inline(i)}</li>`).join('')}</ul></article>`).join('')),
};

// ---------- markdown for llms-full.txt ----------
const md = (p) => {
  const lines = [`# ${plain(p.heading || site.tagline)}`, '', plain(p.lede || p.description), ''];
  for (const b of p.blocks) {
    if (b.heading) lines.push(`## ${plain(b.heading)}`, '');
    if (b.type === 'hero') lines.push(plain(b.lede), '');
    if (b.type === 'definition') lines.push(plain(b.text), '');
    if (b.type === 'story' || b.type === 'gestures') site.gestures.forEach((g) => lines.push(`- **${g.label} (${g.title}):** ${g.slide} ${g.tap} Uses: ${g.tech}.`));
    if (b.type === 'cards') b.items.forEach((i) => lines.push(`### ${i.title}`, plain(i.text), ''));
    if (b.type === 'text') b.paragraphs.forEach((t) => lines.push(plain(t), ''));
    if (b.type === 'list') b.items.forEach((i) => lines.push(`- ${plain(i)}`));
    if (b.type === 'steps') b.items.forEach((i, n) => lines.push(`${n + 1}. ${plain(i)}`));
    if (b.type === 'table') {
      lines.push(`| ${b.columns.join(' | ')} |`, `| ${b.columns.map(() => '---').join(' | ')} |`);
      b.rows.forEach((r) => lines.push(`| ${r.map(plain).join(' | ')} |`));
      if (b.note) lines.push('', plain(b.note));
    }
    if (b.type === 'faq') (b.limit ? site.faq.slice(0, b.limit) : site.faq).forEach((f) => lines.push(`**${f.q}**`, plain(f.a), ''));
    if (b.type === 'changelog') site.changelog.forEach((c) => lines.push(`### ${c.version} (${c.date})`, ...c.items.map((i) => `- ${i}`), ''));
    if (b.type === 'cta') lines.push(plain(b.text), '');
    lines.push('');
  }
  return lines.join('\n');
};

// ---------- JSON-LD ----------
const ld = (p, faqItems) => {
  const url = abs(pagePath(p));
  const home = abs('/');
  const graph = [
    { '@type': 'WebSite', '@id': `${home}#website`, url: home, name: site.name, inLanguage: site.locale },
    { '@type': 'Person', '@id': `${home}#author`, name: site.author.name, jobTitle: site.author.role, sameAs: [site.author.github] },
  ];
  const kinds = p.schema || [];
  if (kinds.includes('app')) {
    graph.push({
      '@type': 'SoftwareApplication', '@id': `${home}#app`, name: site.name, description: site.description, url: home,
      image: abs('/assets/icon.png'), applicationCategory: 'UtilitiesApplication', operatingSystem: 'macOS 13 Ventura or later',
      softwareVersion: site.version, datePublished: site.released, processorRequirements: 'Intel x86_64 or Apple silicon (M1, M2, M3, M4, M5)',
      downloadUrl: site.releases, codeRepository: site.repo, author: { '@id': `${home}#author` },
      offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
      featureList: site.gestures.map((g) => `${g.label}: ${g.title}`).concat(['Palm guard while typing', 'Six colour themes', 'Light and dark mode', 'No network access']),
    });
  }
  if (kinds.includes('webpage')) {
    graph.push({ '@type': 'WebPage', '@id': `${url}#webpage`, url, name: p.title, description: p.description, isPartOf: { '@id': `${home}#website` }, about: { '@id': `${home}#app` }, inLanguage: site.locale });
    if (p.slug) {
      graph.push({ '@type': 'BreadcrumbList', itemListElement: [
        { '@type': 'ListItem', position: 1, name: 'Home', item: home },
        { '@type': 'ListItem', position: 2, name: p.navTitle, item: url } ] });
    }
  }
  if (kinds.includes('faq') && faqItems.length) {
    graph.push({ '@type': 'FAQPage', mainEntity: faqItems.map((f) => ({ '@type': 'Question', name: f.q, acceptedAnswer: { '@type': 'Answer', text: plain(f.a) } })) });
  }
  return JSON.stringify({ '@context': 'https://schema.org', '@graph': graph });
};

// ---------- layout ----------
const cssV = hash(path.join(here, 'static', 'style.css'));
const jsV = hash(path.join(here, 'static', 'app.js'));
const initV = hash(path.join(here, 'static', 'theme-init.js'));

const header = (p) => {
  const links = site.nav.map((n) => `<a href="${n.href}"${n.href === pagePath(p) ? ' aria-current="page"' : ''}>${esc(n.label)}</a>`).join('');
  return `<header class="top"><div class="wrap">
    <a class="brand" href="/"><img src="/assets/icon.png" alt="" width="30" height="30"><span>${esc(site.name)}</span></a>
    <nav class="nav-links" aria-label="Main">${links}</nav>
    <div class="nav-end">
      ${modeToggle()}
      <a class="btn sm" href="/download/">Download</a>
      <details class="menu"><summary aria-label="Menu"><span></span><span></span></summary>
        <div class="menu-panel">${links}<a href="/download/">Download</a>${modeToggle()}</div>
      </details>
    </div>
  </div></header>`;
};

const footer = () => `<footer><div class="wrap">
  <div class="foot-grid">
    <div class="foot-brand"><a class="brand" href="/"><img src="/assets/icon.png" alt="" width="26" height="26"><span>${esc(site.name)}</span></a><p>${esc(site.tagline)}</p></div>
    ${site.footer.map((c) => `<nav aria-label="${esc(c.title)}"><h3>${esc(c.title)}</h3>${c.links.map((l) => `<a href="${l.href}">${esc(l.label)}</a>`).join('')}</nav>`).join('')}
  </div>
  <div class="foot-end"><span>${esc(site.copyright)}</span><span>${esc(site.disclaimer)}</span></div>
</div></footer>`;

const pageHead = (p) => `<div class="wrap page-hero">
  <nav class="crumbs" aria-label="Breadcrumb"><a href="/">Home</a><span aria-hidden="true">/</span><span aria-current="page">${esc(p.navTitle)}</span></nav>
  <p class="eyebrow">${esc(p.eyebrow || '')}</p><h1>${inline(p.heading)}</h1><p class="lede">${inline(p.lede || '')}</p></div>`;

const render = (p) => {
  faqShown = [];
  const body = p.blocks.map((b) => blocks[b.type](b)).join('\n');
  const url = abs(pagePath(p));
  const ogImg = abs('/assets/og-image.png');
  const verify = [
    site.verification.google ? `<meta name="google-site-verification" content="${esc(site.verification.google)}">` : '',
    site.verification.bing ? `<meta name="msvalidate.01" content="${esc(site.verification.bing)}">` : '',
  ].join('');
  const title = esc(sub(p.title));
  const desc = esc(plain(p.description));
  return `<!DOCTYPE html>
<html lang="${site.locale}" data-theme="${site.defaultTheme}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>${title}</title>
<meta name="description" content="${desc}">
${SITE_URL ? `<link rel="canonical" href="${url}">` : ''}
<meta name="robots" content="index, follow, max-image-preview:large, max-snippet:-1">
<meta name="author" content="${esc(site.author.name)}">
<meta name="color-scheme" content="light dark">
<meta name="theme-color" content="#f5f5f7" media="(prefers-color-scheme: light)">
<meta name="theme-color" content="#000000" media="(prefers-color-scheme: dark)">
${verify}
<link rel="icon" type="image/png" href="/assets/favicon.png">
<link rel="apple-touch-icon" href="/assets/apple-touch-icon.png">
<meta property="og:type" content="website">
<meta property="og:site_name" content="${esc(site.name)}">
<meta property="og:title" content="${title}">
<meta property="og:description" content="${desc}">
${SITE_URL ? `<meta property="og:url" content="${url}">\n<meta property="og:image" content="${ogImg}">` : ''}
<meta property="og:image:width" content="1200"><meta property="og:image:height" content="630">
<meta property="og:image:alt" content="${esc(site.name)} app icon and the tagline: ${esc(site.tagline)}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="${title}">
<meta name="twitter:description" content="${desc}">
${SITE_URL ? `<meta name="twitter:image" content="${ogImg}">` : ''}
<script src="/theme-init.js?v=${initV}"></script>
<link rel="stylesheet" href="/themes.css?v=${cssV}">
<link rel="stylesheet" href="/style.css?v=${cssV}">
<script type="application/ld+json">${ld(p, faqShown.length ? faqShown : (p.schema || []).includes('faq') ? site.faq : [])}</script>
</head>
<body class="${p.slug ? 'inner' : 'home'}">
<a class="skip" href="#main">Skip to content</a>
${header(p)}
<main id="main">
${p.slug ? pageHead(p) : ''}
${body}
</main>
${footer()}
<script src="/app.js?v=${jsV}" defer></script>
</body>
</html>
`;
};

// The structured data needs the FAQ items that this page shows, so render once to collect them.
const html = (p) => { render(p); return render(p); };

// ---------- output ----------
fs.rmSync(out, { recursive: true, force: true });
fs.mkdirSync(out, { recursive: true });
fs.cpSync(path.join(here, 'static'), out, { recursive: true });

for (const p of pages) {
  const dir = p.slug ? path.join(out, p.slug) : out;
  fs.mkdirSync(dir, { recursive: true });
  fs.writeFileSync(path.join(dir, 'index.html'), html(p));
}

// themes.css: one rule per theme, plus swatch colours (no inline styles, so a strict CSP works)
let themeCss = '/* generated by web/build.mjs from content/site.json */\n';
const sides = ['right', 'left', 'bottom', 'top'];
for (const t of site.themes) {
  themeCss += `:root[data-theme="${t.id}"]{${sides.map((s, i) => `--c-${s}:${t.colors[i]}`).join(';')}}\n`;
  t.colors.forEach((c, i) => { themeCss += `[data-theme-pick="${t.id}"] s:nth-child(${i + 1}){background:${c}}\n`; });
}
fs.writeFileSync(path.join(out, 'themes.css'), themeCss);

// 404
fs.writeFileSync(path.join(out, '404.html'), html({
  slug: '404', navTitle: 'Not found', title: 'Page not found | Trackrim', description: 'This page does not exist.', eyebrow: '404', heading: 'This page slid off the edge',
  lede: 'The page you wanted is not here. Try one of these.', schema: [], blocks: [{ type: 'cta', heading: 'Back to Trackrim', text: 'Start from the home page or download the app.', button: { label: 'Go home', href: '/' } }],
}).replace('index, follow', 'noindex, follow'));

// sitemap, robots, llms
const lastmod = site.released;
if (SITE_URL) {
  fs.writeFileSync(path.join(out, 'sitemap.xml'), `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${pages.map((p) => `  <url><loc>${abs(pagePath(p))}</loc><lastmod>${lastmod}</lastmod><changefreq>${p.slug === '' ? 'weekly' : 'monthly'}</changefreq><priority>${p.slug === '' ? '1.0' : p.slug === 'download' ? '0.9' : '0.7'}</priority></url>`).join('\n')}\n</urlset>\n`);
}
const bots = ['GPTBot', 'OAI-SearchBot', 'ChatGPT-User', 'ClaudeBot', 'Claude-SearchBot', 'PerplexityBot', 'Google-Extended', 'Applebot-Extended'];
fs.writeFileSync(path.join(out, 'robots.txt'), `User-agent: *\nAllow: /\n\n# AI search and answer engines are welcome to read and cite this site.\n${bots.map((b) => `User-agent: ${b}\nAllow: /`).join('\n')}\n${SITE_URL ? `\nSitemap: ${SITE_URL}/sitemap.xml\n` : ''}`);

const list = pages.map((p) => `- [${p.navTitle}](${abs(pagePath(p))}): ${plain(p.description)}`).join('\n');
fs.writeFileSync(path.join(out, 'llms.txt'), `# ${site.name}

> ${site.description} Tap the right edge to mute, tap the top edge to play or pause.

Key facts:
- Price: free. No account, no analytics, no network access.
- Platforms: macOS 13 Ventura or later. One Universal build runs natively on Intel (x86_64, including Core i9 MacBook Pros) and Apple silicon (M1, M2, M3, M4, M5).
- Hardware: any MacBook trackpad or an external Magic Trackpad. Keyboard light needs a backlit keyboard.
- Palm guard: edge gestures are ignored for 0.8 seconds after a key press, so a resting palm does not trigger them while typing.
- Permissions: Accessibility access is needed for play/pause, seek keys and keeping the pointer still. Volume, brightness and keyboard light work without it.
- Distribution: direct download from GitHub Releases, not the Mac App Store, because it uses private macOS frameworks for raw trackpad input. Ad-hoc signed, not notarized.
- Author: ${site.author.name} (${site.author.role.toLowerCase()}).
- Version: ${site.version} (${site.released}).

## Pages
${list}

## Source
- [GitHub repository](${site.repo})
- [Full text of this site](${abs('/llms-full.txt')})
`);
fs.writeFileSync(path.join(out, 'llms-full.txt'), pages.map(md).join('\n\n---\n\n'));

console.log(`Built ${pages.length} pages + 404 into ${path.relative(process.cwd(), out)}/` + (SITE_URL ? ` for ${SITE_URL}` : ' (no SITE_URL: canonical, sitemap and OG urls skipped)'));
