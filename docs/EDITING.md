# Editing the Trackrim website

All content is data. Nothing is hard-coded in the templates.

| What you want to change | File |
| --- | --- |
| Name, tagline, version, links, menu, footer, themes and their colours, the four edge descriptions, the FAQ, the changelog | `web/content/site.json` |
| The text and blocks of a page | `web/content/pages/<page>.json` |
| Colours, spacing, glass effect, fonts | `web/static/style.css` |
| Interactive behaviour (3D scroll story, demo, theme and mode toggle) | `web/static/app.js` |

Rebuild after any change:

```sh
node web/build.mjs
node scripts/preview.mjs   # http://localhost:8765
```

On Netlify the build runs automatically on every push to `main`.

## Page files

Each file in `web/content/pages/` is one page. Its fields: `slug` (empty for the home page), `navTitle`, `title` (the browser and search title), `description` (the search snippet, about 150 characters), `eyebrow`, `heading`, `lede`, `schema` (which structured data to emit: `webpage`, `app`, `faq`) and `blocks`.

Block types: `hero`, `definition`, `story`, `playground`, `cards`, `gestures`, `table`, `text`, `list`, `steps`, `themes`, `faq`, `cta`, `changelog`. Look at an existing page for the fields each one takes.

Inside text you can use `**bold**`, `` `code` ``, `[link text](/page/)` and these placeholders: `{version}`, `{release}`, `{repo}`, `{issues}`, `{author}`, `{role}`, `{name}`. In a button `href`, the words `release`, `repo` and `issues` resolve to those links.

## Add a page

1. Copy a file in `web/content/pages/` and change its `slug` and content.
2. Add it to `nav` or `footer` in `site.json`.
3. Rebuild. The page, its structured data, the sitemap entry and `llms-full.txt` are generated.

## Add or change a theme

Edit `themes` in `site.json`: an `id`, a `name` and four `colors` in the order right, left, bottom, top. The theme picker, the CSS and the page swatches are generated.

## Search and AI visibility

- `site.json` → `verification.google` and `verification.bing` add the Search Console and Bing Webmaster meta tags.
- Set `siteUrl` only if you use a custom domain. Otherwise the build uses Netlify's `URL` variable, or the `SITE_URL` environment variable.
- Every build writes `sitemap.xml`, `robots.txt`, `llms.txt` and `llms-full.txt`.
