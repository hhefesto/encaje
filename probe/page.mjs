// Drives the page (the flake's www) in headless WebKit, as an iPhone 13
// (Playwright's), end to end: the default pictures (the default canvas with
// its own corners, straightened); a canvas photographed askew (drawn here)
// whose corners are dragged onto it and straightened; then a reference and
// a canvas given to the file inputs, the subject outlined on each with two
// overlapping loops (a body, and an arm drawn on its own over it), drawn
// sloppily (10 px outside the figure on both pictures) and snapped onto its
// edges, touched up with the brush, the comparison read back.
//
//   node probe/page.mjs PLAYWRIGHT_CORE DIST OUTDIR [REF CANVAS [LOOPS]]
//
// Without REF and CANVAS the pictures are drawn here: a figure (a body and an
// arm) on 400 x 600, and the same figure 1.5 times larger, turned 3 degrees,
// moved by (60, 40), on 700 x 1000; the loops, 10 px out on both, would give
// a scale under 1.5: snapped, the fit must find the scale 1.5, the turn and
// the move (60, 40) (within what drawing on a phone's pixels allows), and
// the snapped loops lie on the figure's edges. With LOOPS (a JSON file
// {"ref": [[x, y], ...], "can": [...]}, the pictures' own pixels; the
// canvas's corners left at the photo's own) those loops are drawn on the given
// pictures, and the snapped outlines are reported. Screenshots of each step
// go to OUTDIR. Prints a report; `fails` lists the checks that failed (none:
// all well).
import { createServer } from "node:http";
import { readFileSync, existsSync, writeFileSync } from "node:fs";
import { join, extname } from "node:path";

const [core, dist, out, refArg, canArg, loopsArg] = process.argv.slice(2);
const types = { ".html": "text/html", ".js": "text/javascript", ".jpg": "image/jpeg" };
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
// turned 3 degrees (clockwise on the screen), moved by (60, 40)
const body = [[120, 100], [280, 100], [300, 500], [100, 500]];
const arm = [[260, 200], [380, 240], [370, 290], [250, 270]];
const TURN = 3, tc = Math.cos(TURN * Math.PI / 180), ts = Math.sin(TURN * Math.PI / 180);
const sim = ([x, y]) => [1.5 * (tc * x - ts * y) + 60, 1.5 * (ts * x + tc * y) + 40];
// a canvas photographed askew: the canvas's corners on a 900 x 1200 photo
const askew = [[150, 140], [760, 180], [820, 1080], [90, 1010]];
// a polygon drawn d pixels outside itself (each corner pushed out along its
// bisector, enough for a convex-ish shape)
const out_ = (pts, d) => pts.map((q, i) => {
  const a = pts[(i + pts.length - 1) % pts.length], b = pts[(i + 1) % pts.length];
  const n = (u, v) => { const x = v[1] - u[1], y = -(v[0] - u[0]); const l = Math.hypot(x, y); return [x / l, y / l]; };
  const area = pts.reduce((s, p, j) => s + p[0] * pts[(j + 1) % pts.length][1] - pts[(j + 1) % pts.length][0] * p[1], 0);
  const sg = area > 0 ? -1 : 1;
  const n1 = n(a, q), n2 = n(q, b), m = [n1[0] + n2[0], n1[1] + n2[1]], ml = Math.hypot(...m), c = (n1[0] * m[0] + n1[1] * m[1]) / ml;
  return [q[0] + sg * d * m[0] / ml / c, q[1] + sg * d * m[1] / ml / c];
});
// the distance from a point to a polygon's edge
const toEdge = (pts, [x, y]) => Math.min(...pts.map((a, i) => {
  const b = pts[(i + 1) % pts.length], dx = b[0] - a[0], dy = b[1] - a[1];
  const t = Math.max(0, Math.min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy)));
  return Math.hypot(x - a[0] - t * dx, y - a[1] - t * dy);
}));
const pathPts = (d) => [...d.matchAll(/[ML]\s*(\d+) (\d+)/g)].map((m) => [+m[1], +m[2]]);
const loopsOf = (slot) => p.$$eval('#m-' + slot + ' path', (ps) => ps.map((x) => x.getAttribute("d")));
const draw = async (w, h, shapes) => {
  const q = await (await browser.newContext({ deviceScaleFactor: 1 })).newPage();
  await q.setViewportSize({ width: w, height: h });
  const paths = shapes.map((s, i) => `<path d="M${s.map((p) => p.join(" ")).join(" L")} Z" fill="hsl(${20 + i * 160},45%,55%)" stroke="#333" stroke-width="3"/>`).join("");
  await q.setContent(`<body style="margin:0"><svg width="${w}" height="${h}" style="display:block;background:#f4efe6">${paths}</svg></body>`);
  const b = await q.screenshot({ type: "png" });
  await q.close();
  return b;
};
// a picture drawn as given (svg's inside), w x h
const drawSvg = async (w, h, inner) => {
  const q = await (await browser.newContext({ deviceScaleFactor: 1 })).newPage();
  await q.setViewportSize({ width: w, height: h });
  await q.setContent(`<body style="margin:0"><svg width="${w}" height="${h}" style="display:block;background:#e07020">${inner}</svg></body>`);
  const b = await q.screenshot({ type: "png" });
  await q.close();
  return b;
};
// the askew canvas: dark, a triangle of colour in each corner (18% along
// both its sides): red, green, blue, yellow from the top left, clockwise
const askewSvg = () => {
  const P = (q) => q.map((p) => p.join(" ")).join(" ");
  const cols = ["#e02020", "#20c040", "#3070ff", "#f0d020"];
  const tri = (i) => {
    const a = askew[i], b = askew[(i + 1) % 4], c = askew[(i + 3) % 4];
    const t = (u, v) => [u[0] + 0.18 * (v[0] - u[0]), u[1] + 0.18 * (v[1] - u[1])];
    return `<polygon points="${P([a, t(a, b), t(a, c)])}" fill="${cols[i]}"/>`;
  };
  return `<polygon points="${P(askew)}" fill="#1a1f4a"/>` + [0, 1, 2, 3].map(tri).join("");
};
// the corners marked on the canvas's photo (step 2), in its pixels
const corners = () => p.$$eval('[data-pane="raw"] circle.corner', (cs) => cs.map((c) => [+c.getAttribute("cx"), +c.getAttribute("cy")]));
// a corner dragged from where it is to where it goes: the finger down a
// little inside the photo near it, moved by as much
const drag = async (from, to, natW, natH) => {
  await p.locator("#photo-raw").scrollIntoViewIfNeeded();
  const b = await p.locator("#photo-raw").boundingBox();
  const k = b.width / natW;
  const fx = Math.min(Math.max(from[0] * k, 3), natW * k - 3), fy = Math.min(Math.max(from[1] * k, 3), natH * k - 3);
  await p.mouse.move(b.x + fx, b.y + fy);
  await p.mouse.down();
  await p.mouse.move(b.x + fx + (to[0] - from[0]) * k, b.y + fy + (to[1] - from[1]) * k, { steps: 10 });
  await p.mouse.up();
};
const given = !!(refArg && canArg);
const loops = loopsArg ? JSON.parse(readFileSync(loopsArg, "utf8")) : null;
const refBuf = given ? readFileSync(refArg) : await draw(400, 600, [body, arm]);
const canBuf = given ? readFileSync(canArg) : await draw(700, 1000, [body.map(sim), arm.map(sim)]);
const askewBuf = given ? null : await drawSvg(900, 1200, askewSvg());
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

  // 0: the default pictures (the page's own), one button each
  await p.click('button[data-slot="ref"][data-src]');
  await p.waitForSelector(".shot .frame img");
  r.refDefault = await p.textContent(".dims");
  want("the default reference", r.refDefault.includes("801 × 1397"), r.refDefault);
  const srcRef = await p.$eval(".shot .frame img", (i) => i.src);
  await shot("0-default-ref");
  await p.click("text=Next: the canvas");
  // 2: the default canvas: its photo with the default's own corners marked,
  // then straightened
  await p.click('button[data-slot="raw"][data-src]');
  await p.waitForSelector("#photo-raw");
  r.cornersDefault = await corners();
  want("the default canvas's corners", JSON.stringify(r.cornersDefault) === JSON.stringify([[92, 104], [1752, 101], [1757, 2210], [50, 2185]]), r.cornersDefault);
  r.seenDefault = await p.textContent(".corners .seen");
  let lastRaw = await p.$eval("#photo-raw", (i) => i.src);
  await shot("0-default-corners");
  const t2 = Date.now();
  await p.click("text=Straighten →");
  await p.waitForSelector(".shot .frame img");
  r.msStraighten = Date.now() - t2;
  r.canDefault = await p.textContent(".dims");
  want("the default canvas straightened", /straightened/.test(r.canDefault), r.canDefault);
  await shot("0-default-can");

  // 2b: a canvas photographed askew (drawn here): a dark four-sided shape,
  // a colour in each of its corners, on orange. Its corners are dragged
  // from the photo's onto the shape's; straightened, each colour must be in
  // its corner of the rectangle, and the dark all along its sides (7 pixels
  // in), the orange gone
  if (!given) {
    await p.click("text=Move the corners");
    await p.waitForSelector("#photo-raw");
    await p.setInputFiles('input[data-slot="raw"]:not([capture])', file("askew.png", askewBuf));
    await p.waitForFunction((u) => { const i = document.querySelector("#photo-raw"); return i && i.src !== u && i.naturalWidth > 0; }, lastRaw);
    lastRaw = await p.$eval("#photo-raw", (i) => i.src);
    r.cornersWhole = await corners();
    want("a photo's corners start at its own", JSON.stringify(r.cornersWhole) === JSON.stringify([[0, 0], [900, 0], [900, 1200], [0, 1200]]), r.cornersWhole);
    for (let i = 0; i < 4; i++) await drag(r.cornersWhole[i], askew[i], 900, 1200);
    r.cornersDragged = await corners();
    want("the corners dragged onto the shape's", r.cornersDragged.every((q, i) => Math.abs(q[0] - askew[i][0]) <= 2 && Math.abs(q[1] - askew[i][1]) <= 2), r.cornersDragged);
    await shot("0b-askew-corners");
    await p.click("text=Straighten →");
    await p.waitForSelector(".shot .frame img");
    await p.waitForFunction(() => { const i = document.querySelector(".shot .frame img"); return i && i.complete && i.naturalWidth > 0; });
    r.askew = await p.evaluate(() => {
      const i = document.querySelector(".shot .frame img"), c = document.createElement("canvas");
      c.width = i.naturalWidth;
      c.height = i.naturalHeight;
      const g = c.getContext("2d");
      g.drawImage(i, 0, 0);
      const at = (fx, fy) => Array.from(g.getImageData(Math.floor(fx * (c.width - 1)), Math.floor(fy * (c.height - 1)), 1, 1).data.slice(0, 3));
      const e = 7;
      return { w: c.width, h: c.height, tl: at(0.06, 0.06), tr: at(0.94, 0.06), br: at(0.94, 0.94), bl: at(0.06, 0.94), mid: at(0.5, 0.5),
        sides: [0.25, 0.5, 0.75].flatMap((t) => [at(t, e / c.height), at(1 - e / c.width, t), at(t, 1 - e / c.height), at(e / c.width, t)]) };
    });
    const near = (a, b) => a.every((v, k) => Math.abs(v - b[k]) <= 60);
    want("red in the top left", near(r.askew.tl, [224, 32, 32]), r.askew.tl);
    want("green in the top right", near(r.askew.tr, [32, 192, 64]), r.askew.tr);
    want("blue in the bottom right", near(r.askew.br, [48, 112, 255]), r.askew.br);
    want("yellow in the bottom left", near(r.askew.bl, [240, 208, 32]), r.askew.bl);
    want("dark in the middle", near(r.askew.mid, [26, 31, 74]), r.askew.mid);
    want("no orange along the sides", r.askew.sides.every((q) => !near(q, [224, 112, 32])), r.askew.sides);
    await shot("0b-askew-flat");
  }
  await p.click(".navb >> text=Reference");
  await p.waitForSelector('.shot input[data-slot="ref"]:not([capture])', { state: "attached" });

  // 1: the reference, from the library (the input without capture)
  await p.setInputFiles('input[data-slot="ref"]:not([capture])', file(given ? refArg : "ref.png", refBuf));
  await p.waitForFunction((u) => { const i = document.querySelector(".shot .frame img"); return i && i.src !== u; }, srcRef);
  r.refDims = await p.textContent(".dims");
  want("reference read", given || r.refDims.includes("400 × 600"), r.refDims);
  await p.click("text=Next: the canvas");

  // 2: the canvas, "taken" (the input with capture); its corners left at
  // the photo's own, so straightening changes nothing
  await p.waitForSelector('input[data-slot="raw"][capture]', { state: "attached" });
  await p.setInputFiles('input[data-slot="raw"][capture]', file(given ? canArg : "canvas.png", canBuf));
  await p.waitForFunction((u) => { const i = document.querySelector("#photo-raw"); return i && i.src !== u && i.naturalWidth > 0; }, lastRaw);
  r.cornersCanvas = await corners();
  r.rawCanvas = await p.$eval("#photo-raw", (i) => [i.naturalWidth, i.naturalHeight]);
  await shot("1b-canvas-corners");
  await p.click("text=Straighten →");
  await p.waitForSelector(".shot .frame img");
  r.canDims = await p.textContent(".dims");
  want("the canvas as it was", given || r.canDims.includes("700 × 1000"), r.canDims);
  await p.click("text=Next: outline");

  // 3: outline. On a phone one picture shows at a time
  await p.waitForSelector("#photo-ref");
  await shot("2-outline-empty");
  r.say0 = await p.textContent(".say");
  const nat = async (slot) => p.evaluate((s) => document.querySelector("#photo-" + s).naturalWidth, slot);
  const rw = await nat("ref"), cw = await nat("can");
  if (loops) {
    // the given loops, snapped; the outlines reported
    await loop("#photo-ref", loops.ref, rw);
    await p.waitForTimeout(100);
    r.refLoops = await loopsOf("ref");
    await shot("3-outline-ref");
    await p.click(".tab >> text=Canvas");
    await loop("#photo-can", loops.can, cw);
    await p.waitForTimeout(100);
    r.canLoops = await loopsOf("can");
    await shot("4-outline-can");
  } else {
  const t0 = Date.now();
  await loop("#photo-ref", out_(body, 10), rw);
  r.msBody = Date.now() - t0;
  r.note1 = await p.textContent(".note");
  // snapped: the loop's points lie on the body's edge (its outline, 3 px of
  // stroke), not 10 px out
  const sb = pathPts((await loopsOf("ref"))[0] || "");
  r.snapBody = { n: sb.length, worst: Math.max(...sb.map((q) => toEdge(body, q))), mean: sb.reduce((t, q) => t + toEdge(body, q), 0) / sb.length };
  want("the body's loop snapped onto its edge", sb.length > 20 && r.snapBody.mean < 3 && r.snapBody.worst < 8, r.snapBody);
  // a slip: a tiny loop is not kept
  await loop("#photo-ref", [[200, 300], [203, 300], [203, 303]], rw);
  r.noteSlip = await p.textContent(".note");
  want("a slip is not a loop", /too small/.test(r.noteSlip), r.noteSlip);
  await loop("#photo-ref", out_(arm, 10), rw);
  r.note2 = await p.textContent(".note");
  want("two loops on the reference", /2 loops/.test(r.note2), r.note2);
  r.stays = await p.$eval('[data-pane="ref"]', (e) => e.classList.contains("on"));
  want("the reference stays", r.stays, r.stays);
  await shot("3-outline-ref");
  await p.click(".tab >> text=Canvas");
  await loop("#photo-can", out_(body.map(sim), 10), cw);
  await loop("#photo-can", out_(arm.map(sim), 10), cw);
  // Undo takes the arm away; drawn again
  await p.click("button:text-is(\"Undo\")");
  r.afterUndo = (await loopsOf("can")).length;
  want("undo takes the last loop", r.afterUndo === 1, r.afterUndo);
  await loop("#photo-can", out_(arm.map(sim), 10), cw);
  // the brush: a stroke that takes away across the arm, then one that adds
  // beside it; both undone
  await p.click("[data-tool='2']");
  r.sizeShown = await p.$eval(".size", (e) => !e.classList.contains("off"));
  want("the size shows with the brush", r.sizeShown, r.sizeShown);
  await loop("#photo-can", [[500, 450], [560, 430]], cw);
  r.erase = await p.$$eval('#m-can path', (ps) => ps.map((x) => x.getAttribute("stroke")));
  want("a stroke that takes away", r.erase.length === 3 && r.erase[2] === "#000", r.erase);
  await shot("4b-brush-minus");
  await p.click("[data-tool='1']");
  await loop("#photo-can", [[200, 950], [300, 950]], cw);
  r.add = await p.$$eval('#m-can path', (ps) => ps.map((x) => x.getAttribute("stroke")));
  want("a stroke that adds", r.add.length === 4 && r.add[3] === "#fff", r.add);
  await shot("4c-brush-plus");
  await p.click("button:text-is(\"Undo\")");
  await p.click("button:text-is(\"Undo\")");
  r.afterBrushUndo = (await loopsOf("can")).length;
  want("undo takes strokes away", r.afterBrushUndo === 2, r.afterBrushUndo);
  await p.click("[data-tool='0']");
  r.tabs = await p.$$eval(".sides .tab", (ts) => ts.map((t) => t.textContent));
  want("both outlined", r.tabs.every((t) => t.endsWith("✓")), r.tabs);
  await shot("4-outline-can");
  }

  // 4: compare
  const t1 = Date.now();
  await p.click("text=Compare →");
  await p.waitForSelector(".view .fitted");
  r.msCompare = Date.now() - t1;
  r.fitted = await p.$eval(".view .fitted", (g) => g.getAttribute("transform"));
  r.sayCompare = await p.textContent(".compare .say");
  const m = /matrix\(([-\d.e]+) ([-\d.e]+) ([-\d.e]+) ([-\d.e]+) ([-\d.e]+) ([-\d.e]+)\)/.exec(r.fitted || "");
  if (!given && !loops) {
    want("the fit's form", !!m && +m[1] === +m[4] && +m[2] === -m[3], r.fitted);
    if (m) {
      r.fit = { s: Math.hypot(+m[1], +m[2]), turn: Math.atan2(+m[2], +m[1]) * 180 / Math.PI, bx: +m[5], by: +m[6] };
      // a CSS pixel is 1.1 px of the reference and 1.9 of the canvas here
      want("scale about 1.5", Math.abs(r.fit.s - 1.5) <= 0.03, r.fit);
      want("turned about 3 degrees", Math.abs(r.fit.turn - TURN) <= 0.5, r.fit);
      want("move about (60, 40)", Math.abs(r.fit.bx - 60) <= 8 && Math.abs(r.fit.by - 40) <= 8, r.fit);
      const told = /turned (\d+(\.\d)?)° clockwise/.exec(r.sayCompare);
      want("the turn told", !!told && Math.abs(+told[1] - TURN) <= 0.5, r.sayCompare);
    }
  }
  await shot("5-compare-outlines");
  await p.click(".tab >> text=Ghost");
  r.ghost = await p.$$eval(".view .ghost", (g) => g.map((x) => x.getAttribute("mask")));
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
