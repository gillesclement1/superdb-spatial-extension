// usage: node docs/architecture/render.mjs [name ...]
// Renders architecture.html (or the named pages) to PNG next to it: an 1800 px page at scale 1.1, so 1980 px wide.
// Needs playwright-core (npm install playwright-core, or PLAYWRIGHT_CORE=/path/to/playwright-core) and an installed
// Chrome (or CHROME_CHANNEL=chromium after npx playwright install chromium).
import {createRequire} from "node:module";
import {fileURLToPath, pathToFileURL} from "node:url";
import {dirname, join} from "node:path";
const here = dirname(fileURLToPath(import.meta.url));
const {chromium} = createRequire(import.meta.url)(process.env.PLAYWRIGHT_CORE ?? "playwright-core");
const browser = await chromium.launch({channel: process.env.CHROME_CHANNEL ?? "chrome"});
const page = await browser.newPage({viewport: {width: 1800, height: 1000}, deviceScaleFactor: 1.1});
for (const name of process.argv.slice(2).length ? process.argv.slice(2) : ["architecture"]) {
  await page.goto(pathToFileURL(join(here, `${name}.html`)).href);
  await page.screenshot({path: join(here, `${name}.png`), fullPage: true});
  console.log(`${name}.png`);
}
await browser.close();
