// encaje's thin shim: what only the browser can do, nothing decided here.
//
// A picture chosen in an <input type="file" data-slot="ref|can"> (the phone's
// camera with capture="environment", or its library) is drawn again at most
// MAX pixels on its longer side (a 24-megapixel photo would weigh on a phone,
// and finer is not needed to place pins), as a JPEG, and handed to App.bend
// as "slot width height url" (the host's "images", asked once as the page
// opens); "slot busy" as it starts, "slot fail" if it cannot be read. The
// browser turns the photo as its EXIF says (image-orientation: from-image).
// Photos stay on the device: nothing is uploaded. A default picture (a
// button with data-slot and data-src, the page's own web/default/*.jpg) is
// read the same way.
//
// Slots: "ref" (the reference), "raw" (the canvas as photographed) and
// "can" (the canvas straightened: see warp). A default picture's answer ends
// in " preset" (App.bend knows the default canvas's corners).
//
// preset (App.bend asks, for the default result): "slot src mark" -> the
// page's own file src read into the slot as a default picture's button
// does, its answer ending in " mark" ("demo": App.bend then goes on by
// itself). warp gives back a word after what it is asked the same way.
//
// warp (Flat.bend decides, App.bend asks): "W H m11 m12 m13 m21 m22 m23 m31
// m32 m33" -> the raw photo drawn again as a W x H picture, each pixel
// (its middle, X + .5, Y + .5) read bilinearly from the photo where the map
// m (rows of a 3 x 3, projective) puts it; or "same": the raw photo as it is.
// The answer comes on the images channel as "can W H url" ("can busy"
// first, "can fail" if it cannot be done), and the snap reads "can" from it.
//
// pixels (Lines.bend asks, as Compare opens: the reference's, "ref", then
// the canvas's, "can", whose lines go over the reference): "slot W H" -> the
// slot's picture drawn W x H, its colours as "W H " then three characters a
// pixel ('0' + each channel, 8 bits), row by row; "fail" if there is none.
// Answered a frame later (the page shows it is tracing first); what is
// traced is Lines.bend's.
//
// samples (Blob.bend's snap asks): "slot x y x y ..." (the picture's own
// pixels) -> "slot " and, for each place, its colour as three characters
// '0'..'o' (6 bits a channel), read bilinearly from a copy of the picture at
// most SMALL pixels long (so smoothed). Where to read and what to make of it
// is App.bend's and Blob.bend's.
//
// export (App.bend asks, from Compare's Export): one picture or more, U+001E
// between them (the result as shown and, on Lines, the result the other
// way), each "W H name svg" (an SVG of App.bend's) -> each SVG drawn W x H as
// a PNG file named name, all at once. The pictures in an SVG (this page's
// object URLs) are written into it as data first: an SVG drawn as a picture
// loads nothing. The answer: "share" (1 if this device's share sheet takes
// the files and its pointer is a finger, else 0), then " W H url" for each
// file, in order (url, the file's object URL); or "fail" if any could not
// be made.
//
// share (App.bend asks, once the files are made, and a button with
// data-share): the files last made, to the device's share sheet (a phone's
// saves them to its photos). The browser opens it only within a tap or soon
// after one; a refusal is left at that (Share, a tap, is still there).

const MAX = 2400;
const SMALL = 640;
let told = null;
const small = {};
// each slot's picture as drawn (a canvas: the raw photo is read from it)
const full = {};

const keep = (slot, img, w0, h0) => {
  const k = Math.min(1, SMALL / Math.max(w0, h0));
  const w = Math.max(1, Math.round(w0 * k)), h = Math.max(1, Math.round(h0 * k));
  const c = document.createElement("canvas");
  c.width = w;
  c.height = h;
  const g = c.getContext("2d", { willReadFrequently: true });
  g.drawImage(img, 0, 0, w, h);
  return { w, h, d: g.getImageData(0, 0, w, h).data };
};

const read = (s, x, y, out) => {
  const fx = Math.min(Math.max(x, 0), s.w - 1), fy = Math.min(Math.max(y, 0), s.h - 1);
  const x0 = Math.floor(fx), y0 = Math.floor(fy);
  const x1 = Math.min(x0 + 1, s.w - 1), y1 = Math.min(y0 + 1, s.h - 1);
  const ax = fx - x0, ay = fy - y0;
  for (let c = 0; c < 3; c++) {
    const v =
      (1 - ay) * ((1 - ax) * s.d[(y0 * s.w + x0) * 4 + c] + ax * s.d[(y0 * s.w + x1) * 4 + c]) +
      ay * ((1 - ax) * s.d[(y1 * s.w + x0) * 4 + c] + ax * s.d[(y1 * s.w + x1) * 4 + c]);
    out.push(48 + Math.min(63, Math.round(v) >> 2));
  }
};

const shrink = (file, slot) =>
  new Promise((ok, no) => {
    const src = URL.createObjectURL(file);
    const img = new Image();
    img.onload = () => {
      const w0 = img.naturalWidth, h0 = img.naturalHeight;
      const k = Math.min(1, MAX / Math.max(w0, h0));
      const w = Math.max(1, Math.round(w0 * k)), h = Math.max(1, Math.round(h0 * k));
      const c = document.createElement("canvas");
      c.width = w;
      c.height = h;
      c.getContext("2d").drawImage(img, 0, 0, w, h);
      small[slot] = { ...keep(slot, img, w0, h0), k: Math.min(1, SMALL / Math.max(w0, h0)) / k };
      full[slot] = c;
      URL.revokeObjectURL(src);
      c.toBlob((b) => (b ? ok({ url: URL.createObjectURL(b), w, h }) : no(new Error("toBlob"))), "image/jpeg", 0.9);
    };
    img.onerror = () => {
      URL.revokeObjectURL(src);
      no(new Error("decode"));
    };
    img.src = src;
  });

const urls = {};

// a picture for a slot, as a file or as the promise of one (mark: a word
// said after the picture: "preset", a default picture; "demo", one read
// for the default result)
const take = (slot, file, mark) => {
  if (!told) return;
  told(slot + " busy");
  Promise.resolve(file)
    .then((f) => shrink(f, slot))
    .then(
      ({ url, w, h }) => {
        if (urls[slot]) URL.revokeObjectURL(urls[slot]);
        urls[slot] = url;
        told(slot + " " + w + " " + h + " " + url + (mark ? " " + mark : ""));
      },
      () => told(slot + " fail"),
    );
};

document.addEventListener("change", (ev) => {
  const t = ev.target;
  if (!t || !t.matches || !t.matches("input[type=file][data-slot]")) return;
  const slot = t.dataset.slot, f = t.files && t.files[0];
  t.value = "";
  if (f) take(slot, f);
});

// one of the page's own files, as a chosen one
const fetched = (src) => fetch(src).then((r) => (r.ok ? r.blob() : Promise.reject(new Error("fetch"))));

// a default picture (a button with data-slot and data-src, App.bend's
// preset): the page's own file, read as a chosen one is. Read as the click
// begins (capture), before the page answers it: a click that changes the
// page can leave its button standing as another (the next step's preset)
document.addEventListener("click", (ev) => {
  const t = ev.target && ev.target.closest && ev.target.closest("button[data-slot][data-src]");
  if (!t) return;
  take(t.dataset.slot, fetched(t.dataset.src), "preset");
}, true);

// the raw photo through the map m, W x H (see warp above)
const warp = (src, W, H, m) => {
  const sw = src.width, sh = src.height;
  const sd = src.getContext("2d", { willReadFrequently: true }).getImageData(0, 0, sw, sh).data;
  const c = document.createElement("canvas");
  c.width = W;
  c.height = H;
  const g = c.getContext("2d");
  const out = g.createImageData(W, H), od = out.data;
  for (let Y = 0; Y < H; Y++) {
    const y = Y + 0.5;
    for (let X = 0; X < W; X++) {
      const x = X + 0.5;
      const z = m[6] * x + m[7] * y + m[8];
      const u = Math.min(Math.max((m[0] * x + m[1] * y + m[2]) / z - 0.5, 0), sw - 1);
      const v = Math.min(Math.max((m[3] * x + m[4] * y + m[5]) / z - 0.5, 0), sh - 1);
      const x0 = Math.floor(u), y0 = Math.floor(v), x1 = Math.min(x0 + 1, sw - 1), y1 = Math.min(y0 + 1, sh - 1);
      const ax = u - x0, ay = v - y0, o = (Y * W + X) * 4;
      const p00 = (y0 * sw + x0) * 4, p01 = (y0 * sw + x1) * 4, p10 = (y1 * sw + x0) * 4, p11 = (y1 * sw + x1) * 4;
      for (let k = 0; k < 3; k++)
        od[o + k] = (1 - ay) * ((1 - ax) * sd[p00 + k] + ax * sd[p01 + k]) + ay * ((1 - ax) * sd[p10 + k] + ax * sd[p11 + k]);
      od[o + 3] = 255;
    }
  }
  g.putImageData(out, 0, 0);
  return c;
};

// a picture as text: three characters a pixel (see pixels above)
const asText = (src, W, H) => {
  const c = document.createElement("canvas");
  c.width = W;
  c.height = H;
  const g = c.getContext("2d", { willReadFrequently: true });
  g.drawImage(src, 0, 0, W, H);
  const d = g.getImageData(0, 0, W, H).data, n = W * H, parts = [];
  const buf = new Uint16Array(3 * 4096);
  for (let i = 0; i < n; i += 4096) {
    const m = Math.min(4096, n - i);
    for (let j = 0; j < m; j++) {
      const o = (i + j) * 4;
      buf[3 * j] = 48 + d[o];
      buf[3 * j + 1] = 48 + d[o + 1];
      buf[3 * j + 2] = 48 + d[o + 2];
    }
    parts.push(String.fromCharCode.apply(null, buf.subarray(0, 3 * m)));
  }
  return W + " " + H + " " + parts.join("");
};

// a URL's file as data (a data: URL)
const asData = (u) =>
  fetch(u)
    .then((r) => r.blob())
    .then((b) => new Promise((ok, no) => {
      const f = new FileReader();
      f.onload = () => ok(f.result);
      f.onerror = () => no(f.error);
      f.readAsDataURL(b);
    }));

// the files last made (export), each with its object URL
let made = null;

const share = () => {
  if (!made || !navigator.share) return;
  navigator.share({ files: made.map((m) => m.file) }).catch(() => {});
};

document.addEventListener("click", (ev) => {
  if (ev.target && ev.target.closest && ev.target.closest("button[data-share]")) share();
}, true);

// one picture, "W H name svg", as a PNG file (see export above)
const png = (arg) => {
  const a = arg.indexOf(" "), b = arg.indexOf(" ", a + 1), c = arg.indexOf(" ", b + 1);
  const W = +arg.slice(0, a), H = +arg.slice(a + 1, b), name = arg.slice(b + 1, c);
  let svg = arg.slice(c + 1);
  if (!(W > 0 && H > 0) || c < 0) return Promise.reject(new Error("arg"));
  const us = [...new Set([...svg.matchAll(/href='(blob:[^']*)'/g)].map((m) => m[1]))];
  return Promise.all(us.map((u) => asData(u).then((d) => [u, d])))
    .then((ds) => {
      for (const [u, d] of ds) svg = svg.split("'" + u + "'").join("'" + d + "'");
      const img = new Image();
      return new Promise((ok, no) => {
        img.onload = () => ok(img);
        img.onerror = () => no(new Error("svg"));
        img.src = "data:image/svg+xml;charset=utf-8," + encodeURIComponent(svg);
      });
    })
    // (WebKit may draw an SVG's own pictures only once they are decoded)
    .then((img) => (img.decode ? img.decode().then(() => img, () => img) : img))
    .then((img) => new Promise((ok, no) => {
      const cv = document.createElement("canvas");
      cv.width = W;
      cv.height = H;
      cv.getContext("2d").drawImage(img, 0, 0, W, H);
      cv.toBlob((bl) => (bl ? ok(bl) : no(new Error("toBlob"))), "image/png");
    }))
    .then((bl) => ({ W, H, bl, file: new File([bl], name, { type: "image/png" }) }));
};

const exportPng = (arg, done) => {
  Promise.all(arg.split("\u001e").map(png)).then((fs) => {
    if (made) for (const m of made) URL.revokeObjectURL(m.url);
    made = fs.map((f) => ({ file: f.file, url: URL.createObjectURL(f.bl) }));
    let can = false;
    try {
      can = !!(navigator.canShare && navigator.canShare({ files: fs.map((f) => f.file) }) && matchMedia("(pointer: coarse)").matches);
    } catch (e) {}
    done((can ? 1 : 0) + fs.map((f, i) => " " + f.W + " " + f.H + " " + made[i].url).join(""));
  }, () => done("fail"));
};

export const host = {
  export: exportPng,
  share: () => {
    share();
  },
  images: (_arg, done) => {
    told = done;
  },
  pixels: (arg, done) => {
    const t = arg.split(" "), src = full[t[0]], W = +t[1], H = +t[2];
    setTimeout(() => {
      if (!src || !(W > 0 && H > 0)) return done("fail");
      let s;
      try {
        s = asText(src, W, H);
      } catch (e) {
        return done("fail");
      }
      done(s);
    }, 30);
  },
  // a default picture the page asks for itself (App.bend's default result):
  // "slot src mark", read as the click above reads one
  preset: (arg) => {
    const t = arg.split(" ");
    take(t[0], fetched(t[1]), t[2] || "preset");
  },
  warp: (arg) => {
    const t = arg.split(" "), src = full.raw;
    // (a word after what is asked comes back after the picture: "demo")
    const word = t[0] === "same" ? t[1] : t[11], mark = word ? " " + word : "";
    if (!told) return;
    if (!src) return told("can fail");
    if (t[0] === "same") {
      small.can = small.raw;
      full.can = src;
      if (urls.can) URL.revokeObjectURL(urls.can);
      urls.can = null;
      return told("can " + src.width + " " + src.height + " " + urls.raw + mark);
    }
    const W = +t[0], H = +t[1], m = t.slice(2, 11).map(Number);
    if (!(W > 0 && H > 0) || m.length !== 9 || m.some((x) => !isFinite(x))) return told("can fail");
    told("can busy");
    // (a frame first, so the page shows it is working)
    setTimeout(() => {
      let c;
      try {
        c = warp(src, W, H, m);
      } catch (e) {
        return told("can fail");
      }
      small.can = { ...keep("can", c, W, H), k: Math.min(1, SMALL / Math.max(W, H)) };
      full.can = c;
      c.toBlob((b) => {
        if (!b) return told("can fail");
        if (urls.can) URL.revokeObjectURL(urls.can);
        urls.can = URL.createObjectURL(b);
        told("can " + W + " " + H + " " + urls.can + mark);
      }, "image/jpeg", 0.92);
    }, 30);
  },
  samples: (arg) => {
    const t = arg.split(" ");
    const slot = t[0], s = small[slot], out = [];
    if (s) for (let i = 1; i + 1 < t.length; i += 2) read(s, +t[i] * s.k, +t[i + 1] * s.k, out);
    let str = "";
    for (let i = 0; i < out.length; i += 4096) str += String.fromCharCode(...out.slice(i, i + 4096));
    return slot + " " + str;
  },
};
