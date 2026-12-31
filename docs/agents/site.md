# Work on the website

`site/` holds one front page at `/` and the user docs at `/docs`. [Nimbus](https://nimbus-docs.com) builds them as plain files, on the Node of `mise.toml`. Read [writing.md](writing.md) first.

`./drive site help` lists the commands. `./drive check` runs `./drive site check`, which needs no network and no `node_modules`.

## Where a change goes

| To change | Edit |
| --- | --- |
| The name, the web address or the address of the pictures | `site/site.json`, and no other file |
| The page of a tool | `contract/` or `site/data/examples.json`, then run `./drive contract` |
| A guide | `site/src/content/docs/docs/`, and `site/sidebar.ts` for its place |
| The front page | `site/src/pages/index.astro`, and `site/src/demos/` for its drawings |
| The look | the tokens at the top of `site/src/styles/workshop.css`, which hold for day and night |

A page in `site/src/content/docs/docs/tools/` is generated. The next run of `./drive contract` takes away what you write there. A tool page describes our tool: what compares Blood Drive with Cua Driver goes on `help/cua-driver.mdx`.

As long as `site.json` names no address, the build leaves out canonical links and the sitemap, and it keeps search engines away.

## Claims

A guide says only what the code does today. `./drive site check` (`tools/site.blood`) looks up each tool, input, command and error code in the code. It cannot judge a sentence, so compare that with the source yourself.

The drawings on the front page speak with the words of the driver:

1. `site/src/demos/words.json` holds each text with its source file. The check fails when that file does not say it.
2. `site/src/demos/replies.js` builds each request and reply from them. Astro calls it for the first state, and the script of the drawing calls it for the rest. So a page without JavaScript shows a true state too.
3. Give a `Sheet` each text that it can show in `all`. It takes the height of the longest one, and the page does not jump.

Call a drawing a drawing.

## What cost us time

- Nimbus refuses to build without `site/nimbus.json`.
- A picture that is no SVG stays out of git. The four of the README have a fixed address, and a moving one loads only after a press on its button.
- `clip-path` cuts an outline off. A thing with stepped corners shows its focus as an inner shadow.
- Look at a page only in a headless browser, at 390 and at 1440 pixels, by day and by night.
