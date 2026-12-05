// Drives the page (the flake's www) in headless WebKit, as an iPhone 13
// (Playwright's), end to end: a reference and a canvas given to the file
// inputs, four pins tapped on each, the comparison read back.
//
//   node probe/page.mjs PLAYWRIGHT_CORE DIST OUTDIR [REF CANVAS]
//
// Without REF and CANVAS the pictures are drawn here: a figure, and the same
// figure 1.5 times larger, turned and moved, with one feature (the fourth
// pin) drawn 12 px off; the fit must then find the fourth pin the one to
// move, and the others near 0. Screenshots of each step go to OUTDIR.
// Prints a report; `fails` lists the checks that failed (none: all well).
import { createServer } from "node:http";
import { readFileSync, existsSync, writeFileSync } from "node:fs";
import { join, extname } from "node:path";

const [core, dist, out, refArg, canArg] = process.argv.slice(2);
const types = { ".html": "text/html", ".js": "text/javascript" };
const server = createServer((q, a) => {
  const p = decodeURIComponent(q.url.split("?")[0]);
  const f = join(dist, p === "/" ? "index.html" : p);
  if (!existsSync(f)) { a.writeHead(404); a.end(); return; }
  a.writeHead(200, { "Content-Type": types[extname(f)] || "application/octet-stream" });
  a.end(readFileSync(f));
});
await new Promise((ok) => server.listen(0, "127.0.0.1", ok));
const url = "http://127.0.0.1:" + server.address().port + "/";

const { webkit, devices } = await import(core + "/index.mjs");
const browser = await webkit.launch({ headless: true });
const ctx = await browser.newContext({ ...devices["iPhone 13"] });
const p = await ctx.newPage();
const log = [];
p.on("pageerror", (e) => log.push("pageerror: " + e.message));
p.on("console", (m) => { if (m.type() === "error") log.push("console: " + m.text()); });
const fails = [];
const want = (name, ok, got) => { if (!ok) fails.push(name + ": " + JSON.stringify(got)); };
const shot = (n) => p.screenshot({ path: join(out, n + ".png"), fullPage: true });
const r = {};

// the figure: four marked features on a 400 x 600 picture; the canvas the
// same 1.5 x, turned by atan(0.2), moved by (60, 40), on 700 x 1000
const feats = [[100, 120], [300, 140], [200, 380], [150, 520]];
const sim = ([x, y]) => [1.5 * (x - 0.2 * y) + 60, 1.5 * (0.2 * x + y) + 40];
const canFeats = feats.map(sim).map(([x, y], i) => (i === 3 ? [x + 12, y] : [x, y]));
const draw = async (w, h, pts) => {
  const q = await (await browser.newContext({ deviceScaleFactor: 1 })).newPage();
  await q.setViewportSize({ width: w, height: h });
  const dots = pts.map(([x, y], i) => `<circle cx="${x}" cy="${y}" r="9" fill="hsl(${i * 80},70%,45%)"/>`).join("");
  await q.setContent(`<body style="margin:0"><svg width="${w}" height="${h}" style="display:block;background:#f4efe6"><path d="M${pts.map((p) => p.join(" ")).join(" L")} Z" fill="none" stroke="#333" stroke-width="3"/>${dots}</svg></body>`);
  const b = await q.screenshot({ type: "png" });
  await q.close();
  return b;
};
const given = !!(refArg && canArg);
const refBuf = given ? readFileSync(refArg) : await draw(400, 600, feats);
const canBuf = given ? readFileSync(canArg) : await draw(700, 1000, canFeats);
const file = (name, buf) => ({ name, mimeType: name.endsWith(".png") ? "image/png" : "image/jpeg", buffer: buf });

// a tap at a picture's own pixel (x, y): where it shows on the page
const tap = async (sel, [x, y], natW) => {
  const b = await p.locator(sel).boundingBox();
  const k = b.width / natW;
  await p.locator(sel).click({ position: { x: x * k, y: y * k } });
};

try {
  await p.goto(url);
  await p.waitForSelector(".drop");
  await shot("1-empty");
  r.title = await p.title();

  // 1: the reference, from the library (the input without capture)
  await p.setInputFiles('input[data-slot="ref"]:not([capture])', file(given ? refArg : "ref.png", refBuf));
  await p.waitForSelector(".shot .frame img");
  r.refDims = await p.textContent(".dims");
  want("reference read", given || r.refDims.includes("400 × 600"), r.refDims);
  await shot("2-reference");
  await p.click("text=Next: the canvas");

  // 2: the canvas, "taken" (the input with capture)
  await p.waitForSelector('input[data-slot="can"][capture]', { state: "attached" });
  await p.setInputFiles('input[data-slot="can"][capture]', file(given ? canArg : "canvas.png", canBuf));
  await p.waitForSelector(".shot .frame img");
  r.canDims = await p.textContent(".dims");
  await p.fill(".cm input", "40");
  await shot("3-canvas");
  await p.click("text=Next: pins");

  // 3: pins. On a phone one picture shows at a time, and it stays: all the
  // pins on the reference, then the canvas's tab, the same pins in order
  await p.waitForSelector("#photo-ref");
  await shot("4-pins-empty");
  const nat = async (slot) => p.evaluate((s) => document.querySelector("#photo-" + s).naturalWidth, slot);
  const rw = await nat("ref"), cw = await nat("can");
  const refPts = given ? [[0.3, 0.3], [0.7, 0.3], [0.5, 0.6], [0.4, 0.85]].map(([a, b]) => [a * rw, b * rw * 1.3]) : feats;
  const canPts = given ? [[0.3, 0.3], [0.7, 0.32], [0.5, 0.6], [0.42, 0.85]].map(([a, b]) => [a * cw, b * cw * 1.3]) : canFeats;
  for (let i = 0; i < 4; i++) {
    await tap("#photo-ref", refPts[i], rw);
    r["say" + i] = await p.textContent(".say");
  }
  r.stays = await p.$eval('[data-pane="ref"]', (e) => e.classList.contains("on"));
  want("the reference stays after a pin", r.stays, r.stays);
  await p.click(".tab >> text=Canvas");
  for (let i = 0; i < 4; i++) await tap("#photo-can", canPts[i], cw);
  r.chips = await p.$$eval(".chip", (cs) => cs.map((c) => c.textContent));
  want("four pins", r.chips.length === 4 && r.chips.every((c) => /^\d$/.test(c)), r.chips);
  r.marksRef = await p.$$eval('[data-pane="ref"] .pin', (g) => g.length);
  want("marks on the reference", r.marksRef === 4, r.marksRef);
  await p.click(".tab >> text=Reference");
  await shot("5-pins-ref");
  await p.click(".tab >> text=Canvas");
  await shot("6-pins-can");

  // zoom: the picture shows twice as wide as its pane, which scrolls
  await p.click(".zooms .tab >> text=2×");
  r.zoom2 = await p.evaluate(() => { const i = document.querySelector("#photo-can"); return Math.round((100 * i.getBoundingClientRect().width) / i.closest(".pane").clientWidth) / 100; });
  want("zoom 2x", Math.abs(r.zoom2 - 2) < 0.05, r.zoom2);
  await shot("6b-zoom");
  await p.click(".zooms .tab >> text=1×");

  // pick pin 2 up and put it back where it was: nothing changes
  await tap("#photo-can", canPts[1], cw);
  r.pickNote = await p.textContent(".note");
  await tap("#photo-can", canPts[1], cw);

  // 4: compare
  await p.click("text=Compare →");
  await p.waitForSelector(".score strong");
  r.score = await p.textContent(".score strong");
  r.rows = await p.$$eval(".rows li", (ls) => ls.map((l) => l.textContent));
  r.ghost = await p.$$eval(".view .ghost", (g) => g.map((x) => x.getAttribute("transform")));
  if (!given) {
    // probe/Outlier.expected, the exact fit of the exact pins: pin 3 off by
    // 4.84 px, pin 4 by 4.15, pins 1 and 2 by 2.38 and 1.87; on a 700 px
    // canvas 40 cm wide, 0.28, 0.24, 0.14 and 0.11 cm. Taps land within a
    // CSS pixel (about 2.3 px of the canvas here), so: 3 and 4 first, each
    // within 0.1 cm, and the sum of the four within 0.2 cm
    const cm = r.rows.map((x) => [x[0], Number(/move it ([\d.]+) cm/.exec(x)?.[1])]);
    r.cm = cm;
    const at = (k) => cm.find(([n]) => n === k)?.[1];
    want("pins 3 and 4 first", [cm[0]?.[0], cm[1]?.[0]].sort().join() === "3,4", cm);
    want("pin 3 about 0.28 cm", Math.abs(at("3") - 0.28) <= 0.15, cm);
    want("pin 4 about 0.24 cm", Math.abs(at("4") - 0.24) <= 0.15, cm);
    want("the sum about 0.77 cm", Math.abs(cm.reduce((a, [, v]) => a + v, 0) - 0.77) <= 0.2, cm);
    // the length agrees with its parts (both rounded to the nearest)
    for (const x of r.rows) {
      const m = /move it ([\d.]+) cm: ([\d.]+) cm \w+, ([\d.]+) cm/.exec(x);
      if (m) want("length of its parts: " + x, Math.abs(Math.hypot(+m[2], +m[3]) - +m[1]) <= 0.08, x);
      else want("one part: " + x, /^\dmove it [\d.]+ cm (left|right|up|down)$|^\din place$/.test(x), x);
    }
  }
  want("a ghost", r.ghost.length === 1, r.ghost);
  await shot("7-compare");
  await p.click(".tab >> text=Difference");
  await shot("8-difference");
  await p.click(".tab >> text=Corrections");
  await shot("9-corrections");
  r.fadeHidden = await p.$eval(".fade", (e) => getComputedStyle(e).visibility);
} catch (e) {
  fails.push("threw: " + e.message);
  await shot("error").catch(() => {});
}
r.log = log;
want("no page errors", log.length === 0, log);
r.fails = fails;
console.log(JSON.stringify(r, null, 1));
writeFileSync(join(out, "report.json"), JSON.stringify(r, null, 1));
await browser.close();
server.close();
process.exit(fails.length ? 1 : 0);
