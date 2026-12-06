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
// samples (Blob.bend's snap asks): "slot x y x y ..." (the picture's own
// pixels) -> "slot " and, for each place, its colour as three characters
// '0'..'o' (6 bits a channel), read bilinearly from a copy of the picture at
// most SMALL pixels long (so smoothed). Where to read and what to make of it
// is App.bend's and Blob.bend's.

const MAX = 2400;
const SMALL = 640;
let told = null;
const small = {};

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

// a picture for a slot, as a file or as the promise of one
const take = (slot, file) => {
  if (!told) return;
  told(slot + " busy");
  Promise.resolve(file)
    .then((f) => shrink(f, slot))
    .then(
      ({ url, w, h }) => {
        if (urls[slot]) URL.revokeObjectURL(urls[slot]);
        urls[slot] = url;
        told(slot + " " + w + " " + h + " " + url);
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

// a default picture (a button with data-slot and data-src, App.bend's
// preset): the page's own file, read as a chosen one is
document.addEventListener("click", (ev) => {
  const t = ev.target && ev.target.closest && ev.target.closest("button[data-slot][data-src]");
  if (!t) return;
  take(t.dataset.slot, fetch(t.dataset.src).then((r) => (r.ok ? r.blob() : Promise.reject(new Error("fetch")))));
});

export const host = {
  images: (_arg, done) => {
    told = done;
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
