// Drives the page (the flake's www) in headless WebKit, as an iPhone 13
// (Playwright's), end to end: a reference and a canvas given to the file
// inputs, the subject outlined on each with two overlapping loops (a body,
// and an arm drawn on its own over it), the comparison read back.
//
//   node probe/page.mjs PLAYWRIGHT_CORE DIST OUTDIR [REF CANVAS]
//
// Without REF and CANVAS the pictures are drawn here: a figure (a body and an
// arm) on 400 x 600, and the same figure 1.5 times larger, moved by (60, 40),
// on 700 x 1000; the fit must then find the scale 1.5 and the move (60, 40)
// (within what drawing on a phone's pixels allows). Screenshots of each step
// go to OUTDIR. Prints a report; `fails` lists the checks that failed (none:
// all well).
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

// the figure: a body and an arm that overlaps it; the canvas the same 1.5 x,
// moved by (60, 40)
const body = [[120, 100], [280, 100], [300, 500], [100, 500]];
const arm = [[260, 200], [380, 240], [370, 290], [250, 270]];
const sim = ([x, y]) => [1.5 * x + 60, 1.5 * y + 40];
const draw = async (w, h, shapes) => {
  const q = await (await browser.newContext({ deviceScaleFactor: 1 })).newPage();
  await q.setViewportSize({ width: w, height: h });
  const paths = shapes.map((s, i) => `<path d="M${s.map((p) => p.join(" ")).join(" L")} Z" fill="hsl(${20 + i * 160},45%,55%)" stroke="#333" stroke-width="3"/>`).join("");
  await q.setContent(`<body style="margin:0"><svg width="${w}" height="${h}" style="display:block;background:#f4efe6">${paths}</svg></body>`);
  const b = await q.screenshot({ type: "png" });
  await q.close();
  return b;
};
const given = !!(refArg && canArg);
const refBuf = given ? readFileSync(refArg) : await draw(400, 600, [body, arm]);
const canBuf = given ? readFileSync(canArg) : await draw(700, 1000, [body.map(sim), arm.map(sim)]);
const file = (name, buf) => ({ name, mimeType: name.endsWith(".png") ? "image/png" : "image/jpeg", buffer: buf });

// a loop through a picture's own pixels, with a finger (the mouse: pointer
// events), in small steps along each edge, back to the start
const loop = async (sel, pts, natW) => {
  await p.locator(sel).scrollIntoViewIfNeeded();
  const b = await p.locator(sel).boundingBox();
  const vh = p.viewportSize().height;
  if (b.y < 0 || b.y + b.height > vh) fails.push("the picture fits the screen: " + JSON.stringify([b.y, b.height, vh]));
  const k = b.width / natW;
  const at = ([x, y]) => [b.x + x * k, b.y + y * k];
  const [x0, y0] = at(pts[0]);
  await p.mouse.move(x0, y0);
  await p.mouse.down();
  for (const q of [...pts.slice(1), pts[0]]) {
    const [x, y] = at(q);
    await p.mouse.move(x, y, { steps: 12 });
  }
  await p.mouse.up();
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
  await p.click("text=Next: the canvas");

  // 2: the canvas, "taken" (the input with capture)
  await p.waitForSelector('input[data-slot="can"][capture]', { state: "attached" });
  await p.setInputFiles('input[data-slot="can"][capture]', file(given ? canArg : "canvas.png", canBuf));
  await p.waitForSelector(".shot .frame img");
  r.canDims = await p.textContent(".dims");
  await p.click("text=Next: outline");

  // 3: outline. On a phone one picture shows at a time
  await p.waitForSelector("#photo-ref");
  await shot("2-outline-empty");
  r.say0 = await p.textContent(".say");
  const nat = async (slot) => p.evaluate((s) => document.querySelector("#photo-" + s).naturalWidth, slot);
  const rw = await nat("ref"), cw = await nat("can");
  const t0 = Date.now();
  await loop("#photo-ref", body, rw);
  r.msBody = Date.now() - t0;
  r.note1 = await p.textContent(".note");
  // a slip: a tiny loop is not kept
  await loop("#photo-ref", [[200, 300], [203, 300], [203, 303]], rw);
  r.noteSlip = await p.textContent(".note");
  want("a slip is not a loop", /too small/.test(r.noteSlip), r.noteSlip);
  await loop("#photo-ref", arm, rw);
  r.note2 = await p.textContent(".note");
  want("two loops on the reference", /2 loops/.test(r.note2), r.note2);
  r.pathsRef = await p.$$eval('[data-pane="ref"] .marks path', (ps) => ps.length);
  r.stays = await p.$eval('[data-pane="ref"]', (e) => e.classList.contains("on"));
  want("the reference stays", r.stays, r.stays);
  await shot("3-outline-ref");
  await p.click(".tab >> text=Canvas");
  await loop("#photo-can", body.map(sim), cw);
  await loop("#photo-can", arm.map(sim), cw);
  // Undo takes the arm away; drawn again
  await p.click("button:text-is(\"Undo\")");
  r.afterUndo = await p.$$eval('[data-pane="can"] .marks g[opacity] path', (ps) => ps.length);
  want("undo takes the last loop", r.afterUndo === 1, r.afterUndo);
  await loop("#photo-can", arm.map(sim), cw);
  r.tabs = await p.$$eval(".sides .tab", (ts) => ts.map((t) => t.textContent));
  want("both outlined", r.tabs.every((t) => t.endsWith("✓")), r.tabs);
  await shot("4-outline-can");

  // 4: compare
  const t1 = Date.now();
  await p.click("text=Compare →");
  await p.waitForSelector(".view .fitted");
  r.msCompare = Date.now() - t1;
  r.fitted = await p.$eval(".view .fitted", (g) => g.getAttribute("transform"));
  const m = /matrix\(([-\d.e]+) 0 0 ([-\d.e]+) ([-\d.e]+) ([-\d.e]+)\)/.exec(r.fitted || "");
  if (!given) {
    want("the fit's form", !!m, r.fitted);
    if (m) {
      r.fit = { s: +m[1], bx: +m[3], by: +m[4] };
      // a CSS pixel is 1.1 px of the reference and 1.9 of the canvas here
      want("scale about 1.5", Math.abs(r.fit.s - 1.5) <= 0.03, r.fit);
      want("move about (60, 40)", Math.abs(r.fit.bx - 60) <= 8 && Math.abs(r.fit.by - 40) <= 8, r.fit);
    }
  }
  await shot("5-compare-outlines");
  await p.click(".tab >> text=Ghost");
  r.ghost = await p.$$eval(".view .ghost", (g) => g.map((x) => x.getAttribute("clip-path")));
  want("a ghost cut to the outline", r.ghost.length === 1 && r.ghost[0] === "url(#cut)", r.ghost);
  await shot("6-ghost");
  await p.click(".tab >> text=Difference");
  await shot("7-difference");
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
