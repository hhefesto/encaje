// encaje's thin shim: what only the browser can do, nothing decided here.
//
// A picture chosen in an <input type="file" data-slot="ref|can"> (the phone's
// camera with capture="environment", or its library) is drawn again at most
// MAX pixels on its longer side (a 24-megapixel photo would weigh on a phone,
// and finer is not needed to place pins), as a JPEG, and handed to App.bend
// as "slot width height url" (the host's "images", asked once as the page
// opens); "slot busy" as it starts, "slot fail" if it cannot be read. The
// browser turns the photo as its EXIF says (image-orientation: from-image).
// Photos stay on the device: nothing is uploaded.

const MAX = 2400;
let told = null;

const shrink = (file) =>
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

document.addEventListener("change", (ev) => {
  const t = ev.target;
  if (!t || !t.matches || !t.matches("input[type=file][data-slot]")) return;
  const slot = t.dataset.slot, f = t.files && t.files[0];
  t.value = "";
  if (!f || !told) return;
  told(slot + " busy");
  shrink(f).then(
    ({ url, w, h }) => {
      if (urls[slot]) URL.revokeObjectURL(urls[slot]);
      urls[slot] = url;
      told(slot + " " + w + " " + h + " " + url);
    },
    () => told(slot + " fail"),
  );
});

export const host = {
  images: (_arg, done) => {
    told = done;
  },
};
