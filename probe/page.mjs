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
// pictures, and the snapped outlines are reported. Without them, the phone's
// path follows (by touch, the default pictures, on to the canvas by the
// bar's Next: see `phone` below), and the desktop's (both pictures side by
// side). Screenshots of each step go to OUTDIR. Prints a report; `fails`
// lists the checks that failed (none: all well). With PAGE_URL in the
// environment the page is that one (the live site), not DIST served here.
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
const url = process.env.PAGE_URL || "http://127.0.0.1:" + server.address().port + "/";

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
  // (on the outline step what happened is said in the card's first line)
  r.note1 = await p.textContent(".pins .say");
  // snapped: the loop's points lie on the body's edge (its outline, 3 px of
  // stroke), not 10 px out
  const sb = pathPts((await loopsOf("ref"))[0] || "");
  r.snapBody = { n: sb.length, worst: Math.max(...sb.map((q) => toEdge(body, q))), mean: sb.reduce((t, q) => t + toEdge(body, q), 0) / sb.length };
  want("the body's loop snapped onto its edge", sb.length > 20 && r.snapBody.mean < 3 && r.snapBody.worst < 8, r.snapBody);
  // a slip: a tiny loop is not kept
  await loop("#photo-ref", [[200, 300], [203, 300], [203, 303]], rw);
  r.noteSlip = await p.textContent(".pins .say");
  want("a slip is not a loop", /too small/.test(r.noteSlip), r.noteSlip);
  await loop("#photo-ref", out_(arm, 10), rw);
  r.note2 = await p.textContent(".pins .say");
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

// The phone's path, by touch (the user, 12-08, on an iPhone: "I got to that
// screen and couldn't get to the next step"): the default reference and
// canvas, the canvas straightened through its corners, the reference
// outlined; then a tap and a swipe on it (each said, where it can be seen),
// on to the canvas by the bar's Next, the canvas outlined, and Compare.
// Screenshots (the screen as seen, not the whole page) go to OUTDIR as
// phone-*.png. Buttons are tapped (Playwright's touchscreen); a finger's
// path is made in the page as pointer events of type touch on the picture
// (Playwright's touchscreen only taps; the picture keeps the finger, as a
// touch's implicit capture does). WebKit places a made event's offset as
// if the page were not scrolled (its pageY is its clientY: probe 12-08, a
// made event 150 px off at scrollY 150, the mouse's and the touchscreen's
// right), so the error is measured first, on an event the page does not
// listen to, and taken off.
const phone = async () => {
  const R = {};
  const c = await browser.newContext({ ...devices["iPhone 13"] });
  c.setDefaultTimeout(10000);
  const q = await c.newPage();
  q.on("pageerror", (e) => log.push("phone pageerror: " + e.message));
  q.on("console", (m) => { if (m.type() === "error") log.push("phone console: " + m.text()); });
  const sh = (n) => q.screenshot({ path: join(out, "phone-" + n + ".png") });
  const tap = async (sel) => { await q.locator(sel).first().scrollIntoViewIfNeeded(); await q.locator(sel).first().tap(); };
  // on the screen: all of it inside the viewport
  const seen = (sel) => q.$eval(sel, (e) => { const b = e.getBoundingClientRect(); return b.height > 0 && b.top >= 0 && b.bottom <= innerHeight; });
  const told = () => q.textContent(".pins .say");
  const tabs = () => q.$$eval(".sides .tab", (ts) => ts.map((t) => t.textContent));
  const next = () => q.$$eval(".bar button", (bs) => bs.filter((b) => b.classList.contains("primary")).map((b) => ({ text: b.textContent, on: !b.disabled })));
  const finger = async (sel, pts) => {
    await q.locator(sel).scrollIntoViewIfNeeded();
    return q.$eval(sel, (img, pts) => {
      const b = img.getBoundingClientRect(), k = b.width / img.naturalWidth;
      let got = null;
      img.addEventListener("pointerover", (e) => { got = [e.offsetX, e.offsetY]; }, { once: true });
      img.dispatchEvent(new PointerEvent("pointerover", { clientX: b.left + 10, clientY: b.top + 10 }));
      const dx = 10 - got[0], dy = 10 - got[1];
      const scr = pts.map(([x, y]) => [b.left + x * k, b.top + y * k]);
      const under = document.elementFromPoint(scr[0][0], scr[0][1]);
      const path = [];
      for (let i = 0; i + 1 < scr.length; i++) {
        const [u, v] = [scr[i], scr[i + 1]], n = Math.max(1, Math.ceil(Math.hypot(v[0] - u[0], v[1] - u[1]) / 3));
        for (let j = 0; j < n; j++) path.push([u[0] + (v[0] - u[0]) * j / n, u[1] + (v[1] - u[1]) * j / n]);
      }
      path.push(scr[scr.length - 1]);
      const ev = (type, [x, y]) => img.dispatchEvent(new PointerEvent(type, { bubbles: true, cancelable: true, composed: true, pointerId: 7, pointerType: "touch", isPrimary: true, clientX: x + dx, clientY: y + dy, button: 0, buttons: type === "pointerup" ? 0 : 1, width: 20, height: 20, pressure: type === "pointerup" ? 0 : 0.5 }));
      ev("pointerdown", path[0]);
      for (const s of path.slice(1)) ev("pointermove", s);
      ev("pointerup", path[path.length - 1]);
      return { n: path.length, fix: [dx, dy], under: under ? under.id : null };
    }, pts);
  };
  const closed = (pts) => [...pts, pts[0]];
  await q.goto(url);
  await q.waitForSelector(".drop");
  await tap('button[data-slot="ref"][data-src]');
  await q.waitForSelector(".shot .frame img");
  await tap("text=Next: the canvas");
  await tap('button[data-slot="raw"][data-src]');
  await q.waitForSelector("#photo-raw");
  await tap("text=Straighten →");
  await q.waitForSelector(".shot .frame img");
  await tap("text=Next: outline");
  await q.waitForSelector("#photo-ref");
  await q.waitForFunction(() => { const i = document.querySelector("#photo-ref"); return i.complete && i.naturalWidth > 0; });
  // the reference (web/default/ref.jpg, 801 x 1397): a loop round the man
  // and the baby he holds, as the user drew it
  const dad = [[159, 53], [400, 76], [415, 461], [506, 287], [672, 287], [748, 483], [795, 800], [763, 1103], [687, 1390], [189, 1390], [204, 1072], [15, 770], [15, 529], [143, 423], [68, 196]];
  R.ref = await finger("#photo-ref", closed(dad));
  want("phone: the finger starts on the reference", R.ref.under === "photo-ref", R.ref);
  await q.waitForTimeout(200);
  R.tabs1 = await tabs();
  want("phone: the reference outlined", R.tabs1[0].endsWith("✓") && !R.tabs1[1].endsWith("✓"), R.tabs1);
  R.said1 = await told();
  R.next1 = await next();
  want("phone: a way on to the canvas", R.next1.some((b) => b.on && /canvas/.test(b.text)), R.next1);
  // the way on where the eye is: the bar's Next, or the canvas's tab (just
  // over the picture) standing out as the way on
  R.goTab = await q.$$eval(".sides .tab.go", (ts) => ts.map((t) => t.textContent));
  R.wayOnSeen = { next: R.next1.some((b) => b.on) && await seen(".bar .primary:not([disabled])"), tab: R.goTab.length === 1 && await seen(".sides .tab.go") };
  want("phone: the canvas's tab is the way on", R.goTab.length === 1 && /Canvas/.test(R.goTab[0]), R.goTab);
  want("phone: the way on is on the screen", R.wayOnSeen.next || R.wayOnSeen.tab, R.wayOnSeen);
  want("phone: what to do is said", /same subject on the canvas/.test(R.said1), R.said1);
  await sh("1-reference-outlined");
  // a tap on the picture (a finger put down and lifted): told, not taken
  // for a loop, and told where it is seen
  const b = await q.locator("#photo-ref").boundingBox();
  await q.touchscreen.tap(b.x + b.width * 0.5, b.y + b.height * 0.3);
  await q.waitForTimeout(100);
  R.said2 = await told();
  R.seen2 = await seen(".pins .say");
  want("phone: a tap is told as a tap", /tap does not make a loop/.test(R.said2), R.said2);
  want("phone: the tap's answer is on the screen", R.seen2, R.seen2);
  await sh("2-tap");
  // a swipe up the picture, as one scrolls a page: too small, and said so
  R.swipe = await finger("#photo-ref", [[420, 1100], [430, 500]]);
  await q.waitForTimeout(100);
  R.said3 = await told();
  R.seen3 = await seen(".pins .say");
  want("phone: a swipe is too small, and said so", /too small/.test(R.said3), R.said3);
  want("phone: the swipe's answer is on the screen", R.seen3, R.seen3);
  R.loopsRef = (await q.$$eval("#m-ref path", (ps) => ps.length));
  want("phone: the slips keep nothing", R.loopsRef === 1, R.loopsRef);
  await sh("3-swipe");
  // on, by the bar's Next
  await tap(".bar .primary:not([disabled])");
  await q.waitForTimeout(100);
  R.shown4 = await q.$$eval(".pane.on", (ps) => ps.map((x) => x.dataset.pane));
  R.said4 = await told();
  want("phone: Next shows the canvas", R.shown4.length === 1 && R.shown4[0] === "can", R.shown4);
  want("phone: the canvas's turn is said", /on the canvas/.test(R.said4), R.said4);
  await sh("4-canvas");
  // the canvas (the default, straightened): snap off, so the loop stays
  // as the finger drew it and its points can be checked against the
  // finger's (each within 12 of the canvas's pixels of the path drawn)
  await tap(".snap");
  R.canNat = await q.$eval("#photo-can", (i) => [i.naturalWidth, i.naturalHeight]);
  const box = [[0.25, 0.12], [0.75, 0.1], [0.82, 0.92], [0.2, 0.9]].map(([x, y]) => [Math.round(x * R.canNat[0]), Math.round(y * R.canNat[1])]);
  R.can = await finger("#photo-can", closed(box));
  want("phone: the finger starts on the canvas", R.can.under === "photo-can", R.can);
  await q.waitForTimeout(200);
  const cp = pathPts((await q.$$eval("#m-can path", (ps) => ps.map((x) => x.getAttribute("d"))))[0] || "");
  R.canPts = { n: cp.length, worst: cp.length ? Math.max(...cp.map((s) => toEdge(box, s))) : null };
  want("phone: the canvas's loop where the finger went", cp.length > 20 && R.canPts.worst <= 12, R.canPts);
  R.tabs5 = await tabs();
  want("phone: both outlined", R.tabs5.every((t) => t.endsWith("✓")), R.tabs5);
  R.next5 = await next();
  want("phone: Compare open", R.next5.length === 1 && R.next5[0].on && /Compare/.test(R.next5[0].text), R.next5);
  await sh("5-canvas-outlined");
  await tap(".bar .primary:not([disabled])");
  await q.waitForSelector(".view .fitted", { timeout: 20000 });
  R.compare = await q.textContent(".compare .say");
  await sh("6-compare");
  await c.close();
  return R;
};

// The desktop: both pictures side by side, the one being drawn on marked;
// the mouse. Next moves the mark to the other; both outlined, Compare.
// Screenshots: desk-*.png
const desk = async () => {
  const R = {};
  const c = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  c.setDefaultTimeout(10000);
  const q = await c.newPage();
  q.on("pageerror", (e) => log.push("desk pageerror: " + e.message));
  const mloop = async (sel, pts) => {
    await q.locator(sel).scrollIntoViewIfNeeded();
    const b = await q.locator(sel).boundingBox(), k = b.width / await q.$eval(sel, (i) => i.naturalWidth);
    const at = ([x, y]) => [b.x + x * k, b.y + y * k];
    await q.mouse.move(...at(pts[0]));
    await q.mouse.down();
    for (const s of [...pts.slice(1), pts[0]]) await q.mouse.move(...at(s), { steps: 12 });
    await q.mouse.up();
  };
  await q.goto(url);
  await q.click('button[data-slot="ref"][data-src]');
  await q.waitForSelector(".shot .frame img");
  await q.click("text=Next: the canvas");
  await q.click('button[data-slot="raw"][data-src]');
  await q.waitForSelector("#photo-raw");
  await q.click("text=Straighten →");
  await q.waitForSelector(".shot .frame img");
  await q.click("text=Next: outline");
  await q.waitForSelector("#photo-ref");
  await q.waitForFunction(() => ["ref", "can"].every((s) => { const i = document.querySelector("#photo-" + s); return i.complete && i.naturalWidth > 0; }));
  R.boxes = await q.$$eval("#photo-ref, #photo-can", (is) => is.map((i) => { const b = i.getBoundingClientRect(); return [Math.round(b.left), Math.round(b.right), Math.round(b.width)]; }));
  want("desk: both pictures, side by side", R.boxes.length === 2 && R.boxes.every((x) => x[2] > 100) && R.boxes[0][1] <= R.boxes[1][0], R.boxes);
  await mloop("#photo-ref", [[150, 60], [700, 300], [760, 1300], [200, 1350]]);
  await q.waitForTimeout(150);
  R.next1 = await q.$$eval(".bar .primary", (bs) => bs.map((b) => b.textContent + (b.disabled ? " (off)" : "")));
  want("desk: Next to the canvas", R.next1.length === 1 && /Next: the canvas/.test(R.next1[0]) && !/off/.test(R.next1[0]), R.next1);
  await q.click(".bar .primary");
  R.on = await q.$$eval(".pane.on", (ps) => ps.map((x) => x.dataset.pane));
  want("desk: the canvas marked", R.on.length === 1 && R.on[0] === "can", R.on);
  await q.screenshot({ path: join(out, "desk-1-outline.png") });
  const cn = await q.$eval("#photo-can", (i) => [i.naturalWidth, i.naturalHeight]);
  await mloop("#photo-can", [[0.2, 0.1], [0.8, 0.1], [0.8, 0.9], [0.2, 0.9]].map(([x, y]) => [x * cn[0], y * cn[1]]));
  await q.waitForTimeout(150);
  await q.click("text=Compare →");
  await q.waitForSelector(".view .fitted", { timeout: 20000 });
  R.compare = await q.textContent(".compare .say");
  await q.screenshot({ path: join(out, "desk-2-compare.png") });
  await c.close();
  return R;
};

if (!given && !loops) {
  try { r.phone = await phone(); } catch (e) { fails.push("phone: threw: " + e.message); }
  try { r.desk = await desk(); } catch (e) { fails.push("desk: threw: " + e.message); }
}
r.log = log;
want("no page errors", log.length === 0, log);
r.fails = fails;
console.log(JSON.stringify(r, null, 1));
writeFileSync(join(out, "report.json"), JSON.stringify(r, null, 1));
await browser.close();
server.close();
process.exit(fails.length ? 1 : 0);
