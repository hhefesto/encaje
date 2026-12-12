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
//
// Compare's result is the reference's own lines over the canvas, dimmed, the
// covers' outlines not shown (the user, 12-08): on the figure drawn here the
// lines must land on the canvas's figure; on the default pictures, outlined
// as the user outlined them (DAD, DADCAN below), the phone and the desktop
// each save the result (phone-7-result.png, desk-3-result.png) and its lines
// alone at the canvas's size (phone-lines.png, desk-lines.png: probe/agree.sh
// measures them against the lines drawn by hand on 12-05); the size slider,
// a drag with the mouse and Reset are checked. With TARGET_FIT in the
// environment the desktop sets the sliders to bring the lines to that fit
// and saves the result again (desk-4-aligned.png, desk-lines-aligned.png).
//
// The result is both ways (the user, 12-11: "a trace of the reference on
// top of the canvas and a trace of the canvas on top of the reference"):
// beside the canvas's picture, on Lines, the reference with the canvas's own
// lines over it, pink, laid by the fit's inverse. Checked: the two maps
// undo each other; on the figure drawn here the canvas's lines land on the
// reference's figure; the other views show the canvas's picture alone;
// Export makes both files (the other way's at the reference's own pixels),
// a phone's share sheet is offered both at once; the phone shows one
// picture under the other, the desktop side by side; a drag with the mouse
// on the reference's picture moves the canvas's lines with it and the fit
// by as much the other way (one fit), and the size slider scales the two
// inversely.
//
// The default result (the user, 12-11): see demo below.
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
// Compare's result, the reference's lines (Lines.bend), laid on the canvas:
// their path data ("M x y", then steps "l dx dy") in the pixels of the
// reference as read, each point a pixel's middle, through the path's scale
// and the fit's matrix: the points in the canvas's own pixels
// (pane ".rear": the result the other way, the canvas's lines laid on the
// reference by the fit's inverse: the points in the reference's own pixels)
const linesOn = (page, pane = ".view") => page.$eval(pane + " g.lines", (g) => {
  const m = /matrix\(([^)]*)\)/.exec(g.getAttribute("transform"))[1].split(" ").map(Number);
  const p = g.querySelector("path.line"), k = +/scale\(([-\d.e]+)\)/.exec(p.getAttribute("transform"))[1];
  const out = [];
  let x = 0, y = 0;
  for (const t of p.getAttribute("d").matchAll(/([Ml])(-?\d+) (-?\d+)/g)) {
    if (t[1] === "M") { x = +t[2]; y = +t[3]; } else { x += +t[2]; y += +t[3]; }
    const u = k * (x + 0.5), v = k * (y + 0.5);
    out.push([m[0] * u + m[2] * v + m[4], m[1] * u + m[3] * v + m[5]]);
  }
  return { pts: out, lines: (p.getAttribute("d").match(/M/g) || []).length, chars: p.getAttribute("d").length };
});
// Export (the user, 12-08: "a button to export the result"): the result as
// a PNG file at the canvas's own size, read back from its Save link: a PNG,
// its size, the share of its pixels that are opaque (all: the canvas is in
// it, not only the dimming over it, which is half clear), that are the
// lines' cyan (the other way's file: the canvas's lines' pink), and how
// much its brightness varies (the canvas's own picture, not a flat colour)
const pngOf = async (page, link = ".exp a.save") => {
  const href = await page.$eval(link, (a) => a.getAttribute("href"));
  return page.evaluate(async (u) => {
    const b = await (await fetch(u)).blob();
    const head = new Uint8Array(await b.slice(0, 24).arrayBuffer());
    const be = (i) => ((head[i] << 24) | (head[i + 1] << 16) | (head[i + 2] << 8) | head[i + 3]) >>> 0;
    const bm = await createImageBitmap(b);
    const c = document.createElement("canvas");
    c.width = bm.width;
    c.height = bm.height;
    const g = c.getContext("2d");
    g.drawImage(bm, 0, 0);
    const d = g.getImageData(0, 0, c.width, c.height).data, n = d.length / 4;
    let cyan = 0, pink = 0, opaque = 0, s = 0, s2 = 0;
    for (let i = 0; i < d.length; i += 4) {
      if (d[i] < 90 && d[i + 1] > 160 && d[i + 2] > 190) cyan++;
      if (d[i] > 220 && d[i + 1] < 110 && d[i + 2] > 120 && d[i + 2] < 210) pink++;
      if (d[i + 3] === 255) opaque++;
      const l = (d[i] + d[i + 1] + d[i + 2]) / 3;
      s += l;
      s2 += l * l;
    }
    return { type: b.type, png: head[1] === 0x50 && head[2] === 0x4e && head[3] === 0x47, w: be(16), h: be(20), bytes: b.size, opaque: opaque / n, cyan: cyan / n, pink: pink / n, sd: Math.sqrt(Math.max(0, s2 / n - (s / n) ** 2)) };
  }, href);
};
// the canvas's own size, as Compare shows it
const canSize = (page) => page.$eval(".view > img", (i) => [i.naturalWidth, i.naturalHeight]);
// Export pressed where the page saves the file (no share sheet): the
// download, its name, and the file read back
const exportSaved = async (page, file, press) => {
  const [dl] = await Promise.all([page.waitForEvent("download", { timeout: 60000 }), press()]);
  await dl.saveAs(file);
  const buf = readFileSync(file);
  return { name: dl.suggestedFilename(), fileW: buf.readUInt32BE(16), fileH: buf.readUInt32BE(20), said: await page.textContent(".exp .exsay"), ...(await pngOf(page)) };
};
// Export pressed on Lines, where the page saves the files: the result both
// ways, two downloads (in the Save links' order: on the canvas, on the
// reference), each one's name and its file read back
const exportSavedBoth = async (page, files, press) => {
  const dls = [];
  const all = new Promise((ok, no) => {
    const t = setTimeout(() => no(new Error("downloads: " + dls.length + " of " + files.length)), 60000);
    page.on("download", (d) => { dls.push(d); if (dls.length === files.length) { clearTimeout(t); ok(); } });
  });
  await press();
  await all;
  const names = await page.$$eval(".exp a.save", (as) => as.map((a) => a.getAttribute("download")));
  const saids = await page.$$eval(".exp .exsay", (ps) => ps.map((x) => x.textContent));
  const res = [];
  for (let k = 0; k < files.length; k++) {
    const dl = dls.find((d) => d.suggestedFilename() === names[k]);
    if (!dl) { res.push({ missing: names[k], got: dls.map((d) => d.suggestedFilename()) }); continue; }
    await dl.saveAs(files[k]);
    const buf = readFileSync(files[k]);
    res.push({ name: dl.suggestedFilename(), fileW: buf.readUInt32BE(16), fileH: buf.readUInt32BE(20), said: saids[k], ...(await pngOf(page, ".exp a.save.f" + k)) });
  }
  return res;
};
// the reference's own size, as the result the other way shows it
const refSize = (page) => page.$eval(".rear > img", (i) => [i.naturalWidth, i.naturalHeight]);
// the other way's file: the reference's own size, the reference in it, the
// canvas's lines pink
const backOk = (E, [w, h]) =>
  !!E && E.png && E.w === w && E.h === h && E.fileW === w && E.fileH === h && E.name === "encaje-lines-reference.png" && E.opaque > 0.999 && E.sd > 5 && E.pink > 0.0005;
// a matrix(a b c d e f) of the page's, as numbers; m after n; how far from
// the identity (its turn and scale, its move)
const matOf = (t) => (/matrix\(([^)]*)\)/.exec(t || "") || [0, "0 0 0 0 0 0"])[1].split(" ").map(Number);
const matMul = (m, n) => [m[0] * n[0] + m[2] * n[1], m[1] * n[0] + m[3] * n[1], m[0] * n[2] + m[2] * n[3], m[1] * n[2] + m[3] * n[3], m[0] * n[4] + m[2] * n[5] + m[4], m[1] * n[4] + m[3] * n[5] + m[5]];
const offId = (m) => ({ lin: Math.max(Math.abs(m[0] - 1), Math.abs(m[1]), Math.abs(m[2]), Math.abs(m[3] - 1)), move: Math.max(Math.abs(m[4]), Math.abs(m[5])) });
// the result the other way, as the page shows it: the reference under it,
// dimmed, the canvas's lines' colour, and its map
const backOf = (page) => page.$eval(".rear", (v) => ({
  images: v.querySelectorAll("svg image").length, dims: v.querySelectorAll("rect.dim").length,
  stroke: v.querySelector("path.line")?.getAttribute("stroke"), fitted: v.querySelector("g.fitted")?.getAttribute("transform"),
  outlines: v.querySelectorAll(".edge, .tint, .ghost").length, caps: [...document.querySelectorAll(".pair .cap")].map((c) => c.textContent),
}));
const exportOk = (E, [w, h], mode, lines) =>
  E.png && E.w === w && E.h === h && E.fileW === w && E.fileH === h && E.name === "encaje-" + mode + ".png" && E.opaque > 0.999 && E.sd > 5 && (lines ? E.cyan > 0.0005 : true);
// the lines alone, white on black, at the canvas's own size (the result's
// SVG without the canvas and its dimming), as a PNG file: what the
// agreement with the lines drawn by hand is measured on (probe/agree.sh)
const linesPng = async (page, file) => {
  const url = await page.evaluate(async () => {
    const svg = document.querySelector(".view .marks svg").cloneNode(true);
    svg.querySelectorAll("image, rect.dim").forEach((e) => e.remove());
    svg.querySelectorAll("path.line").forEach((e) => e.setAttribute("stroke", "#fff"));
    const [, , W, H] = svg.getAttribute("viewBox").split(" ").map(Number);
    svg.setAttribute("width", W);
    svg.setAttribute("height", H);
    const img = new Image();
    img.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(new XMLSerializer().serializeToString(svg));
    await img.decode();
    const c = document.createElement("canvas");
    c.width = W;
    c.height = H;
    const g = c.getContext("2d");
    g.fillStyle = "#000";
    g.fillRect(0, 0, W, H);
    g.drawImage(img, 0, 0, W, H);
    return c.toDataURL("image/png");
  });
  writeFileSync(file, Buffer.from(url.split(",")[1], "base64"));
};
// The user's own outlines of 12-08 (his screenshot of the result): on the
// default reference (web/default/ref.jpg, 801 x 1397), a loop round the
// man and the baby he holds; on the default canvas straightened (1682 x
// 2097), his canvas's outline as it was drawn, read off the screenshot
const DAD = [[159, 53], [400, 76], [415, 461], [506, 287], [672, 287], [748, 483], [795, 800], [763, 1103], [687, 1390], [189, 1390], [204, 1072], [15, 770], [15, 529], [143, 423], [68, 196]];
const DADCAN = [[391, 145], [473, 100], [600, 82], [764, 82], [818, 109], [845, 173], [855, 291], [851, 382], [827, 473], [809, 564], [785, 618], [800, 673], [855, 687], [955, 691], [991, 745], [1036, 773], [1027, 600], [1036, 520], [1064, 464], [1127, 436], [1200, 433], [1273, 455], [1327, 500], [1355, 545], [1364, 618], [1355, 682], [1382, 764], [1436, 836], [1482, 891], [1509, 945], [1509, 1036], [1491, 1182], [1464, 1273], [1500, 1382], [1491, 1473], [1445, 1527], [1382, 1564], [1342, 1618], [1318, 1709], [1336, 1773], [1400, 1818], [1436, 1891], [1427, 1945], [1373, 2018], [1318, 2082], [1255, 2091], [850, 2091], [436, 2091], [436, 2018], [433, 1818], [436, 1600], [445, 1527], [473, 1509], [418, 1436], [373, 1327], [309, 1182], [282, 1073], [264, 1018], [273, 873], [327, 782], [391, 727], [445, 673], [464, 600], [455, 545], [415, 491], [373, 391], [355, 273], [364, 182]];
const dadCan = ([w, h]) => DADCAN.map(([x, y]) => [Math.round(x * w / 1682), Math.round(y * h / 2097)]);
// a slider under the result set to v (as a finger or the mouse would leave
// it: its value, then its input event)
const knob = (page, tag, v) => page.$eval(`input[data-knob="${tag}"]`, (i, v) => { i.value = String(v); i.dispatchEvent(new Event("input", { bubbles: true })); }, v);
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
  // the result: the reference's lines over the canvas, the covers' outlines
  // not shown (the user, 12-08: they only choose where to trace)
  await p.waitForSelector(".view path.line", { timeout: 30000 });
  r.msLines = Date.now() - t1;
  r.modeShown = await p.$eval(".view", (v) => v.className);
  want("the result is the lines", /\blines\b/.test(r.modeShown), r.modeShown);
  r.outlinesInResult = await p.$$eval(".view .edge, .view .tint, .view .ghost", (es) => es.length);
  want("no outlines in the result", r.outlinesInResult === 0, r.outlinesInResult);
  if (!given && !loops) {
    // the reference's lines land on the canvas's figure: its edges are the
    // reference's under the same scale, turn and move, so each point of
    // the lines is near an edge of the body or the arm as drawn there
    // (the figure's outline is a stroke 3 pixels wide, 4.5 on the canvas:
    // a line runs along one side of it; and the fit is within what a
    // phone's pixels allow): on average within 5 canvas pixels, nine in
    // ten within 8 (about 1% of the canvas's width)
    const L = await linesOn(p);
    const dists = L.pts.map((q) => Math.min(toEdge(body.map(sim), q), toEdge(arm.map(sim), q))).sort((a, b) => a - b);
    r.linesOnFigure = { lines: L.lines, points: dists.length, mean: dists.reduce((a, b) => a + b, 0) / Math.max(dists.length, 1), p90: dists[Math.floor(dists.length * 0.9)] };
    want("the lines land on the canvas's figure", dists.length > 200 && r.linesOnFigure.mean <= 5 && r.linesOnFigure.p90 <= 8, r.linesOnFigure);
  }
  // the result the other way (the user, 12-11): beside it the reference,
  // dimmed, and the canvas's own lines over it, pink, laid by the fit's
  // inverse (the two maps undo each other: one fit)
  await p.waitForSelector(".rear path.line", { timeout: 30000 });
  r.msLinesBack = Date.now() - t1;
  r.back = await backOf(p);
  r.backUndoes = offId(matMul(matOf(await p.$eval(".view .fitted", (g) => g.getAttribute("transform"))), matOf(r.back.fitted)));
  want("the other way: the reference, dimmed, the canvas's lines pink, no outlines", r.back.images === 1 && r.back.dims === 1 && r.back.stroke === "#ff3da5" && r.back.outlines === 0 && r.back.caps.length === 2, r.back);
  want("the other way is the fit's inverse", r.backUndoes.lin < 1e-4 && r.backUndoes.move < 0.05, r.backUndoes);
  r.sayBoth = await p.textContent(".compare .say");
  want("both ways said", /Both ways, by one fit/.test(r.sayBoth), r.sayBoth);
  if (!given && !loops) {
    // the canvas's lines land on the reference's figure (its own pixels: a
    // canvas pixel is two thirds of one), as the reference's do on the
    // canvas's: on average within 4 pixels, nine in ten within 6
    const L = await linesOn(p, ".rear");
    const dists = L.pts.map((q) => Math.min(toEdge(body, q), toEdge(arm, q))).sort((a, b) => a - b);
    r.backOnFigure = { lines: L.lines, points: dists.length, mean: dists.reduce((a, b) => a + b, 0) / Math.max(dists.length, 1), p90: dists[Math.floor(dists.length * 0.9)] };
    want("the canvas's lines land on the reference's figure", dists.length > 200 && r.backOnFigure.mean <= 4 && r.backOnFigure.p90 <= 6, r.backOnFigure);
  }
  await shot("5-compare-lines");
  await p.click(".tab >> text=Outlines");
  r.outlines = await p.$$eval(".view .edge", (es) => es.length);
  want("the outlines on their own tab", r.outlines === 2, r.outlines);
  r.backOffLines = await p.$$eval(".rear", (es) => es.length);
  want("the other way on Lines only", r.backOffLines === 0, r.backOffLines);
  await shot("5b-compare-outlines");
  await p.click(".tab >> text=Ghost");
  r.ghost = await p.$$eval(".view .ghost", (g) => g.map((x) => x.getAttribute("mask")));
  want("a ghost cut to the outline", r.ghost.length === 1 && r.ghost[0] === "url(#cut)", r.ghost);
  r.ghostEdges = await p.$$eval(".view .edge", (es) => es.length);
  want("no outlines over the ghost", r.ghostEdges === 0, r.ghostEdges);
  await shot("6-ghost");
  await p.click(".tab >> text=Difference");
  await shot("7-difference");
  // Export, on Difference (the reference blended as the page's CSS has it,
  // written into the file); then on Lines, the result; a change of view
  // takes the file made away
  r.exportDiff = await exportSaved(p, join(out, "export-diff.png"), () => p.click(".exp button.primary"));
  want("export: Difference as a file", exportOk(r.exportDiff, await canSize(p), "diff", false), r.exportDiff);
  await p.click(".tab >> text=Lines");
  r.exportGone = await p.$$eval(".exp a.save", (as) => as.length);
  want("export: a change of view takes it away", r.exportGone === 0, r.exportGone);
  await p.waitForSelector(".rear path.line", { timeout: 30000 });
  r.exportLines = await exportSavedBoth(p, [join(out, "export-lines.png"), join(out, "export-lines-reference.png")], () => p.click(".exp button.primary"));
  want("export: the result as a file", !!r.exportLines[0] && exportOk(r.exportLines[0], await canSize(p), "lines", true), r.exportLines[0]);
  want("export: the result the other way as a file", backOk(r.exportLines[1], await refSize(p)), r.exportLines[1]);
  await shot("8-exported");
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
  // a phone's share sheet, stood in for (headless WebKit has none): it
  // takes PNG files, and keeps what it was given; the pointer, a finger
  await c.addInitScript(() => {
    window.__shared = [];
    navigator.canShare = (d) => !!(d && d.files && d.files.every((f) => f.type === "image/png"));
    navigator.share = (d) => {
      window.__shared.push(d.files.map((f) => f.name + " " + f.type + " " + f.size).join());
      return Promise.resolve();
    };
    const mm = window.matchMedia.bind(window);
    window.matchMedia = (m) => (m === "(pointer: coarse)" ? { matches: true, media: m, addEventListener() {}, removeEventListener() {} } : mm(m));
  });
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
  R.ref = await finger("#photo-ref", closed(DAD));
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
  // the canvas (the default, straightened): the user's outline of it,
  // snap off, so the loop stays as the finger drew it (it was drawn
  // snapped) and its points can be checked against the finger's (each
  // within 12 of the canvas's pixels of the path drawn)
  await tap(".snap");
  R.canNat = await q.$eval("#photo-can", (i) => [i.naturalWidth, i.naturalHeight]);
  const box = dadCan(R.canNat);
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
  // what Compare says, each time it changes (the tracing is said in order:
  // read as it changes, not when this script next looks)
  await q.evaluate(() => {
    window.__says = [];
    new MutationObserver(() => {
      const t = document.querySelector(".compare .say")?.textContent;
      if (t && t !== window.__says[window.__says.length - 1]) window.__says.push(t);
    }).observe(document.body, { subtree: true, childList: true, characterData: true });
  });
  const t0 = Date.now();
  await tap(".bar .primary:not([disabled])");
  await q.waitForSelector(".view .fitted", { timeout: 20000 });
  R.tracing = await q.textContent(".compare .say");
  // the result: the reference's lines, traced on the phone (WebKit)
  await q.waitForSelector(".view path.line", { timeout: 60000 });
  R.msLines = Date.now() - t0;
  // the result the other way: the canvas's lines, traced after the
  // reference's, on the reference, under the canvas's picture (a phone
  // shows one under the other: nothing behind a tab)
  await q.waitForSelector(".rear path.line", { timeout: 60000 });
  R.msLinesBack = Date.now() - t0;
  R.compare = await q.textContent(".compare .say");
  R.fitted = await q.$eval(".view .fitted", (g) => g.getAttribute("transform"));
  R.lines = await linesOn(q).then((L) => ({ lines: L.lines, points: L.pts.length, chars: L.chars }));
  R.outlinesInResult = await q.$$eval(".view .edge, .view .tint, .view .ghost", (es) => es.length);
  want("phone: the result is the lines, no outlines", R.lines.lines > 50 && R.outlinesInResult === 0, [R.lines, R.outlinesInResult]);
  R.back = await backOf(q);
  R.backLines = await linesOn(q, ".rear").then((L) => ({ lines: L.lines, points: L.pts.length, chars: L.chars }));
  R.backUndoes = offId(matMul(matOf(R.fitted), matOf(R.back.fitted)));
  R.stack = await q.evaluate(() => [".view", ".rear"].map((s) => { const b = document.querySelector(s).getBoundingClientRect(); return [Math.round(b.top), Math.round(b.bottom), Math.round(b.width)]; }));
  want("phone: the other way is the canvas's lines on the reference", R.backLines.lines > 50 && R.back.images === 1 && R.back.dims === 1 && R.back.stroke === "#ff3da5" && R.back.outlines === 0, [R.backLines, R.back]);
  want("phone: the other way is the fit's inverse", R.backUndoes.lin < 1e-4 && R.backUndoes.move < 0.05, R.backUndoes);
  R.says = await q.evaluate(() => window.__says.slice());
  const saidAt = (re) => R.says.findIndex((t) => re.test(t));
  want("phone: said in order, the reference's lines, the canvas's, both ways", saidAt(/Tracing the reference/) >= 0 && saidAt(/Tracing your canvas/) > saidAt(/Tracing the reference/) && saidAt(/Both ways, by one fit/) > saidAt(/Tracing your canvas/) && /Both ways, by one fit/.test(R.compare), [R.says, R.compare]);
  want("phone: one picture under the other", R.stack[1][0] >= R.stack[0][1] && R.stack.every((b) => b[2] > 100), R.stack);
  await sh("6-compare");
  await q.locator(".view").screenshot({ path: join(out, "phone-7-result.png") });
  await q.locator(".rear").screenshot({ path: join(out, "phone-7b-result-back.png") });
  await linesPng(q, join(out, "phone-lines.png"));
  // the lines sized by hand: the Size slider to 97%, the fit's scale 0.97
  // times as much; Reset puts it back
  const scaleOf = async () => { const m = /matrix\(([^ ]+) ([^ ]+)/.exec(await q.$eval(".view .fitted", (g) => g.getAttribute("transform"))); return Math.hypot(+m[1], +m[2]); };
  const s0 = await scaleOf();
  const backScaleOf = async () => { const m = matOf(await q.$eval(".rear .fitted", (g) => g.getAttribute("transform"))); return Math.hypot(m[0], m[1]); };
  const b0 = await backScaleOf();
  await knob(q, "nsize", 97);
  R.sized = (await scaleOf()) / s0;
  R.sizedBack = (await backScaleOf()) / b0;
  want("phone: the size slider scales the lines", Math.abs(R.sized - 0.97) < 0.001, R.sized);
  want("phone: and the other way's inversely", Math.abs(R.sizedBack - 1 / 0.97) < 0.001, R.sizedBack);
  await sh("8-sized");
  await tap("button:text-is(\"Reset\")");
  R.reset = (await scaleOf()) / s0;
  want("phone: Reset puts them back", Math.abs(R.reset - 1) < 0.0001, R.reset);
  // Export on a phone with a share sheet (stood in for here: see the
  // context's init script): the sheet offered at once with the file, Share
  // offers it again, Save is there too
  await tap(".exp button.primary");
  await q.waitForSelector(".exp button[data-share]", { timeout: 60000 });
  R.sharedAtOnce = await q.evaluate(() => window.__shared.slice());
  await tap(".exp button[data-share]");
  await q.waitForTimeout(100);
  R.shared = await q.evaluate(() => window.__shared.slice());
  R.exported = { said: await q.textContent(".exp .exsay"), ...(await pngOf(q, ".exp a.save.f0")) };
  R.exportedBack = { said: await q.$$eval(".exp .exsay", (ps) => ps.map((x) => x.textContent)), ...(await pngOf(q, ".exp a.save.f1")) };
  want("phone: export offered to the share sheet, both files at once", R.sharedAtOnce.length === 1 && /^encaje-lines\.png image\/png \d+,encaje-lines-reference\.png image\/png \d+$/.test(R.sharedAtOnce[0]) && R.shared.length === 2, [R.sharedAtOnce, R.shared]);
  want("phone: the exported file", R.exported.png && R.exported.opaque > 0.999 && R.exported.cyan > 0.0005 && R.exported.sd > 5 && [R.exported.w, R.exported.h].join() === (await canSize(q)).join(), R.exported);
  want("phone: the exported file the other way", R.exportedBack.png && R.exportedBack.opaque > 0.999 && R.exportedBack.pink > 0.0005 && R.exportedBack.sd > 5 && [R.exportedBack.w, R.exportedBack.h].join() === (await refSize(q)).join() && R.exportedBack.said.length === 2, R.exportedBack);
  await sh("9-exported");
  await c.close();
  return R;
};

// The desktop: both pictures side by side, the one being drawn on marked;
// the mouse. Next moves the mark to the other; both outlined, Compare.
// Screenshots: desk-*.png
const desk = async () => {
  const R = {};
  const c = await browser.newContext({ viewport: { width: 1280, height: 900 }, deviceScaleFactor: 2 });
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
  // the user's outlines (see DAD): the reference's snapped, the canvas's
  // as he left it (snap off)
  await mloop("#photo-ref", DAD);
  await q.waitForTimeout(150);
  R.next1 = await q.$$eval(".bar .primary", (bs) => bs.map((b) => b.textContent + (b.disabled ? " (off)" : "")));
  want("desk: Next to the canvas", R.next1.length === 1 && /Next: the canvas/.test(R.next1[0]) && !/off/.test(R.next1[0]), R.next1);
  await q.click(".bar .primary");
  R.on = await q.$$eval(".pane.on", (ps) => ps.map((x) => x.dataset.pane));
  want("desk: the canvas marked", R.on.length === 1 && R.on[0] === "can", R.on);
  await q.screenshot({ path: join(out, "desk-1-outline.png") });
  const cn = await q.$eval("#photo-can", (i) => [i.naturalWidth, i.naturalHeight]);
  await q.click(".snap");
  await mloop("#photo-can", dadCan(cn));
  await q.waitForTimeout(150);
  const t0 = Date.now();
  await q.click("text=Compare →");
  await q.waitForSelector(".view .fitted", { timeout: 20000 });
  await q.waitForSelector(".view path.line", { timeout: 60000 });
  R.msLines = Date.now() - t0;
  R.canNat = cn;
  R.compare = await q.textContent(".compare .say");
  R.fitted = await q.$eval(".view .fitted", (g) => g.getAttribute("transform"));
  R.lines = await linesOn(q).then((L) => ({ lines: L.lines, points: L.pts.length, chars: L.chars }));
  R.outlinesInResult = await q.$$eval(".view .edge, .view .tint, .view .ghost", (es) => es.length);
  want("desk: the result is the lines, no outlines", R.lines.lines > 50 && R.outlinesInResult === 0, [R.lines, R.outlinesInResult]);
  await q.screenshot({ path: join(out, "desk-2-compare.png") });
  await q.locator(".view").screenshot({ path: join(out, "desk-3-result.png") });
  await linesPng(q, join(out, "desk-lines.png"));
  // the mouse drags the lines: as far as it goes (in the canvas's pixels),
  // the same way
  const fitOf = async () => (/matrix\(([^)]*)\)/.exec(await q.$eval(".view .fitted", (g) => g.getAttribute("transform")))[1].split(" ").map(Number));
  const f0 = await fitOf();
  const vb = await q.locator(".view").boundingBox(), kc = cn[0] / vb.width;
  await q.mouse.move(vb.x + vb.width * 0.5, vb.y + vb.height * 0.4);
  await q.mouse.down();
  await q.mouse.move(vb.x + vb.width * 0.5 + 40, vb.y + vb.height * 0.4 + 30, { steps: 8 });
  await q.mouse.up();
  const f1 = await fitOf();
  R.dragged = { want: [40 * kc, 30 * kc], got: [f1[4] - f0[4], f1[5] - f0[5]], scale: Math.hypot(f1[0], f1[1]) / Math.hypot(f0[0], f0[1]) };
  want("desk: a drag moves the lines with it", Math.abs(R.dragged.got[0] - R.dragged.want[0]) <= 2 * kc && Math.abs(R.dragged.got[1] - R.dragged.want[1]) <= 2 * kc && Math.abs(R.dragged.scale - 1) < 1e-4, R.dragged);
  await q.click("button:text-is(\"Reset\")");
  const f2 = await fitOf();
  want("desk: Reset puts them back", f2.every((v, i) => Math.abs(v - f0[i]) < 1e-3), [f0, f2]);
  // the result the other way, beside it: the canvas's lines on the
  // reference. The mouse drags them too: they go with it, as far and the
  // same way (in the reference's pixels), and the fit on the canvas moves
  // by −a·d (a: its turn and scale), so the two pictures keep one fit
  await q.waitForSelector(".rear path.line", { timeout: 60000 });
  R.msLinesBack = Date.now() - t0;
  R.back = await backOf(q);
  R.backLines = await linesOn(q, ".rear").then((L) => ({ lines: L.lines, points: L.pts.length, chars: L.chars }));
  want("desk: the other way is the canvas's lines on the reference", R.backLines.lines > 50 && R.back.images === 1 && R.back.dims === 1 && R.back.stroke === "#ff3da5" && R.back.outlines === 0, [R.backLines, R.back]);
  const rearOf = async () => matOf(await q.$eval(".rear .fitted", (g) => g.getAttribute("transform")));
  const g0 = await rearOf();
  R.backUndoes = offId(matMul(f2, g0));
  want("desk: the other way is the fit's inverse", R.backUndoes.lin < 1e-4 && R.backUndoes.move < 0.05, R.backUndoes);
  const rn = await refSize(q), rb = await q.locator(".rear").boundingBox(), kr = rn[0] / rb.width;
  R.side = [await q.locator(".view").boundingBox(), rb].map((b) => [Math.round(b.x), Math.round(b.x + b.width), Math.round(b.y)]);
  want("desk: the two results side by side", R.side[0][1] <= R.side[1][0] && Math.abs(R.side[0][2] - R.side[1][2]) < 80, R.side);
  await q.mouse.move(rb.x + rb.width * 0.5, rb.y + rb.height * 0.4);
  await q.mouse.down();
  await q.mouse.move(rb.x + rb.width * 0.5 + 30, rb.y + rb.height * 0.4 + 20, { steps: 8 });
  await q.mouse.up();
  const f3 = await fitOf(), g3 = await rearOf();
  const dr = [30 * kr, 20 * kr];
  R.draggedBack = { want: dr, got: [g3[4] - g0[4], g3[5] - g0[5]], fitWant: [-(f2[0] * dr[0] - f2[1] * dr[1]), -(f2[1] * dr[0] + f2[0] * dr[1])], fitGot: [f3[4] - f2[4], f3[5] - f2[5]], undoes: offId(matMul(f3, g3)) };
  want("desk: a drag on the reference moves the canvas's lines with it", Math.abs(R.draggedBack.got[0] - dr[0]) <= 2 * kr && Math.abs(R.draggedBack.got[1] - dr[1]) <= 2 * kr, R.draggedBack);
  want("desk: and the fit by as much the other way (one fit)", Math.abs(R.draggedBack.fitGot[0] - R.draggedBack.fitWant[0]) <= 2 * kc && Math.abs(R.draggedBack.fitGot[1] - R.draggedBack.fitWant[1]) <= 2 * kc && R.draggedBack.undoes.lin < 1e-4 && R.draggedBack.undoes.move < 0.05, R.draggedBack);
  await q.screenshot({ path: join(out, "desk-3b-dragged-back.png") });
  await q.click("button:text-is(\"Reset\")");
  const f4 = await fitOf();
  want("desk: Reset puts them back again", f4.every((v, i) => Math.abs(v - f0[i]) < 1e-3), [f0, f4]);
  await q.locator(".rear").screenshot({ path: join(out, "desk-3c-result-back.png") });
  // Export: saved at once (no share sheet on a desktop), both files
  R.exportedBoth = await exportSavedBoth(q, [join(out, "desk-export.png"), join(out, "desk-export-reference.png")], () => q.click(".exp button.primary"));
  R.exported = R.exportedBoth[0];
  want("desk: the result exported", !!R.exported && exportOk(R.exported, cn, "lines", true), R.exported);
  want("desk: the result the other way exported", backOk(R.exportedBoth[1], rn), R.exportedBoth[1]);
  await q.screenshot({ path: join(out, "desk-5-exported.png") });
  // With TARGET_FIT ("ax ay bx by": a fit of the reference onto this
  // straightened canvas, as the lines drawn by hand on 12-05 were laid,
  // carried to it), the sliders are set to bring the page's fit there,
  // as the user would by hand, and the result saved again (aligned)
  if (process.env.TARGET_FIT) {
    const [tx, ty, tbx, tby] = process.env.TARGET_FIT.split(" ").map(Number);
    const [ax, ay, , , bx, by] = f0, cx = cn[0] / 2, cy = cn[1] / 2;
    // target = c + q (f0 - c) + d: q = t.a / f0.a, d = t.b - c - q (f0.b - c)
    const n2 = ax * ax + ay * ay, qx = (tx * ax + ty * ay) / n2, qy = (ty * ax - tx * ay) / n2;
    const dx = tbx - cx - (qx * (bx - cx) - qy * (by - cy)), dy = tby - cy - (qy * (bx - cx) + qx * (by - cy));
    R.aligned = { size: 100 * Math.hypot(qx, qy), turn: Math.atan2(qy, qx) * 180 / Math.PI, across: 100 * dx / cn[0], down: 100 * dy / cn[1] };
    await knob(q, "nsize", R.aligned.size.toFixed(1));
    await knob(q, "nturn", R.aligned.turn.toFixed(1));
    await knob(q, "nacross", R.aligned.across.toFixed(1));
    await knob(q, "ndown", R.aligned.down.toFixed(1));
    R.aligned.fit = await fitOf();
    await q.locator(".view").screenshot({ path: join(out, "desk-4-aligned.png") });
    await linesPng(q, join(out, "desk-lines-aligned.png"));
  }
  await c.close();
  return R;
};

// The default result (the user, 12-11: "For the encaje app, also include a
// default result (from the default canvas and reference)"): one tap under
// the first step, on a phone, and the page goes through its own steps with
// the default pair, covered by the outlines kept in Default.bend (the
// user's own of 12-08), to the result both ways. Checked: the steps passed
// (1, 2, 4), the pictures' sizes, both pictures' lines by one fit, the fit
// as worked in probe/Default.expected and, to a few pixels, as the same
// outlines drawn again on the desktop above give it; the outlines are
// there to adjust (step 3: both pictures outlined). Screenshots: demo-*.png
const demo = async (deskFit) => {
  const R = {};
  const c = await browser.newContext({ ...devices["iPhone 13"] });
  c.setDefaultTimeout(10000);
  const q = await c.newPage();
  q.on("pageerror", (e) => log.push("demo pageerror: " + e.message));
  q.on("console", (m) => { if (m.type() === "error") log.push("demo console: " + m.text()); });
  await q.goto(url);
  await q.waitForSelector(".demo button");
  R.offered = await q.$eval(".demo", (d) => { const b = d.querySelector("button").getBoundingClientRect(); return { text: d.textContent, seen: b.height >= 44 && b.top >= 0 && b.bottom <= innerHeight }; });
  want("demo: offered on the first screen, in reach", /default result/.test(R.offered.text) && R.offered.seen, R.offered);
  await q.screenshot({ path: join(out, "demo-0-first.png") });
  // the steps the page shows, each time one changes
  await q.evaluate(() => {
    window.__steps = [];
    new MutationObserver(() => {
      const t = [...document.querySelector("main").classList].find((x) => /^s\d$/.test(x));
      if (t !== window.__steps[window.__steps.length - 1]) window.__steps.push(t);
    }).observe(document.body, { subtree: true, childList: true, attributes: true });
  });
  const t0 = Date.now();
  await q.locator(".demo button").tap();
  await q.waitForSelector(".view path.line", { timeout: 60000 });
  R.msLines = Date.now() - t0;
  await q.waitForSelector(".rear path.line", { timeout: 60000 });
  R.msLinesBack = Date.now() - t0;
  R.steps = await q.evaluate(() => window.__steps.slice());
  want("demo: through the page's own steps", R.steps.filter((x) => x !== "s1").join() === "s2,s4", R.steps);
  R.compare = await q.textContent(".compare .say");
  R.sizes = [await canSize(q), await refSize(q)];
  want("demo: the default pair", R.sizes.join() === "1682,2097,801,1397", R.sizes);
  R.fitted = matOf(await q.$eval(".view .fitted", (g) => g.getAttribute("transform")));
  R.lines = await linesOn(q).then((L) => ({ lines: L.lines, points: L.pts.length }));
  R.back = await backOf(q);
  R.backLines = await linesOn(q, ".rear").then((L) => ({ lines: L.lines, points: L.pts.length }));
  R.backUndoes = offId(matMul(R.fitted, matOf(R.back.fitted)));
  want("demo: the default result, both ways", R.lines.lines > 50 && R.backLines.lines > 50 && R.back.images === 1 && R.back.stroke === "#ff3da5" && /Both ways, by one fit/.test(R.compare), [R.lines, R.backLines, R.back, R.compare]);
  want("demo: by one fit", R.backUndoes.lin < 1e-4 && R.backUndoes.move < 0.05, R.backUndoes);
  // the fit of Default.bend's covers, worked (probe/Default.expected):
  // scale 1.5656394, turn 0.2933031 degrees, move (245.5871, -24.095825)
  const fitOf = (m) => ({ s: Math.hypot(m[0], m[1]), deg: Math.atan2(m[1], m[0]) * 180 / Math.PI, b: [m[4], m[5]] });
  R.fit = fitOf(R.fitted);
  want("demo: the fit is the kept outlines', as worked", Math.abs(R.fit.s - 1.5656394) < 1e-3 && Math.abs(R.fit.deg - 0.2933031) < 0.01 && Math.abs(R.fit.b[0] - 245.5871) < 0.5 && Math.abs(R.fit.b[1] + 24.095825) < 0.5, R.fit);
  if (deskFit) {
    R.deskFit = fitOf(matOf(deskFit));
    want("demo: and as the same outlines drawn again give it, to a few pixels", Math.abs(R.fit.s - R.deskFit.s) < 0.005 && Math.abs(R.fit.deg - R.deskFit.deg) < 0.2 && Math.abs(R.fit.b[0] - R.deskFit.b[0]) < 6 && Math.abs(R.fit.b[1] - R.deskFit.b[1]) < 6, [R.fit, R.deskFit]);
  }
  await q.screenshot({ path: join(out, "demo-1-compare.png") });
  await q.locator(".view").screenshot({ path: join(out, "demo-2-result.png") });
  await q.locator(".rear").screenshot({ path: join(out, "demo-3-result-back.png") });
  // the outlines are there to adjust: step 3, both pictures outlined
  await q.locator("text=Adjust the outlines").scrollIntoViewIfNeeded();
  await q.locator("text=Adjust the outlines").tap();
  await q.waitForSelector(".sides .tab");
  R.tabs = await q.$$eval(".sides .tab", (ts) => ts.map((t) => t.textContent));
  R.refLoop = (await q.$$eval("#m-ref path", (ps) => ps.map((x) => x.getAttribute("d")))).map((d) => (d.match(/[ML]/g) || []).length);
  want("demo: the outlines are there to adjust", R.tabs.length === 2 && R.tabs.every((t) => t.endsWith("✓")) && R.refLoop.join() === "300", [R.tabs, R.refLoop]);
  await q.screenshot({ path: join(out, "demo-4-outlines.png") });
  await c.close();
  return R;
};

if (!given && !loops) {
  try { r.phone = await phone(); } catch (e) { fails.push("phone: threw: " + e.message); }
  try { r.desk = await desk(); } catch (e) { fails.push("desk: threw: " + e.message); }
  try { r.demo = await demo(r.desk && r.desk.fitted); } catch (e) { fails.push("demo: threw: " + e.message); }
}
r.log = log;
want("no page errors", log.length === 0, log);
r.fails = fails;
console.log(JSON.stringify(r, null, 1));
writeFileSync(join(out, "report.json"), JSON.stringify(r, null, 1));
await browser.close();
server.close();
process.exit(fails.length ? 1 : 0);
