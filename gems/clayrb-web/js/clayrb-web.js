// clayrb-web: the JavaScript half of Clayrb::Web.
//
// ClayrbCanvas draws frames encoded by Clayrb::Web::Encoder on a <canvas>
// and measures text for clay. Ruby (in ruby.wasm) drives it through
// Clayrb::Web::Window; you only construct it, or let boot() do it.
//
//   import { boot } from "./clayrb-web.js";
//   await boot({ wasm: "./ruby.wasm", main: "./main.rb" });

const RECT = 1, BORDER = 2, TEXT = 3, IMAGE = 4, CLIP = 5, UNCLIP = 6;

export class ClayrbCanvas {
  // fonts: CSS font-family lists, indexed by clay font_id.
  constructor(canvas, { fonts = ["system-ui, sans-serif"], background = null } = {}) {
    if (typeof canvas === "string") canvas = document.querySelector(canvas);
    if (!canvas) throw new Error("clayrb-web: canvas not found");
    this.canvas = canvas;
    this.context = canvas.getContext("2d");
    this.fonts = fonts;
    this.background = background;
    this.images = [];
    this.onImageLoad = null; // set by Ruby: redraw once an image decodes
    this.scale = 1;
    this.width = 0;
    this.height = 0;
    const m = document.createElement("canvas").getContext("2d");
    this.measureContext = m;
    this.measureFont = null;
    this.measureSpacing = null;
    this.input = createInput(canvas);
    this.resize();
  }

  // Keyboard focus goes to a hidden textarea rather than the canvas: only
  // an editable element gets text from IMEs, dead keys and paste.
  focus() {
    this.input.focus({ preventScroll: true });
  }

  hasFocus() {
    return document.activeElement === this.input;
  }

  // Removes the hidden textarea (Clayrb::Web::Window#close).
  destroy() {
    this.input.remove();
    this.onImageLoad = null;
  }

  // Text typed since the last call (the textarea is emptied).
  takeText() {
    const text = this.input.value;
    this.input.value = "";
    return text;
  }

  // Syncs the backing store with the canvas's CSS size and the display
  // scale. Returns true if anything changed.
  resize() {
    const rect = this.canvas.getBoundingClientRect();
    const scale = window.devicePixelRatio || 1;
    const width = rect.width, height = rect.height;
    if (width === this.width && height === this.height && scale === this.scale) return false;
    this.width = width;
    this.height = height;
    this.scale = scale;
    this.canvas.width = Math.max(1, Math.round(width * scale));
    this.canvas.height = Math.max(1, Math.round(height * scale));
    return true;
  }

  font(fontId, size) {
    const family = this.fonts[fontId] ?? this.fonts[0];
    return `${size}px ${family}`;
  }

  measure(text, fontId, size, spacing) {
    const m = this.measureContext;
    const font = this.font(fontId, size);
    if (font !== this.measureFont) { m.font = font; this.measureFont = font; }
    if (spacing !== this.measureSpacing) {
      if ("letterSpacing" in m) m.letterSpacing = `${spacing}px`;
      this.measureSpacing = spacing;
    }
    let width = 0;
    for (const line of text.split("\n")) width = Math.max(width, m.measureText(line).width);
    return width;
  }

  registerImage(source) {
    let image = source;
    if (typeof source === "string") {
      image = new Image();
      image.decoding = "async";
      image.onload = () => this.onImageLoad?.();
      image.src = source;
    }
    this.images.push(image);
    return this.images.length - 1;
  }

  // Draws one frame encoded by Clayrb::Web::Encoder: `numbers` is base64
  // little-endian Float32s, `strings` a JSON array (or both already
  // decoded). With clear, starts a new frame; without, continues the last
  // one (Ruby splits frames around custom commands it draws itself).
  draw(numbers, strings, clear = true) {
    const ops = typeof numbers === "string" ? decodeFloats(numbers) : numbers;
    const texts = typeof strings === "string" ? JSON.parse(strings) : strings;
    const g = this.context;
    if (clear) {
      this.clips = 0;
      g.setTransform(this.scale, 0, 0, this.scale, 0, 0);
      if (this.background) {
        g.fillStyle = this.background;
        g.fillRect(0, 0, this.width, this.height);
      } else {
        g.clearRect(0, 0, this.width, this.height);
      }
      g.textBaseline = "middle";
    }
    let i = 0;
    const n = ops.length;
    while (i < n) {
      switch (ops[i]) {
        case RECT: {
          const [x, y, w, h] = [ops[i + 1], ops[i + 2], ops[i + 3], ops[i + 4]];
          g.fillStyle = rgba(ops, i + 5);
          const radii = radiiAt(ops, i + 9);
          if (radii) { g.beginPath(); g.roundRect(x, y, w, h, radii); g.fill(); }
          else g.fillRect(x, y, w, h);
          i += 13;
          break;
        }
        case BORDER: {
          drawBorder(g, ops, i);
          i += 17;
          break;
        }
        case TEXT: {
          const [x, y, , h] = [ops[i + 1], ops[i + 2], ops[i + 3], ops[i + 4]];
          let color = rgba(ops, i + 5);
          if (ops[i + 8] === 0) color = "#000"; // unset color -> black, like the raylib renderer
          g.fillStyle = color;
          g.font = this.font(ops[i + 9], ops[i + 10]);
          if ("letterSpacing" in g) g.letterSpacing = `${ops[i + 11]}px`;
          g.fillText(texts[ops[i + 12]], x, y + h / 2);
          i += 13;
          break;
        }
        case IMAGE: {
          const [x, y, w, h] = [ops[i + 1], ops[i + 2], ops[i + 3], ops[i + 4]];
          const image = this.images[ops[i + 13]];
          if (image && ready(image)) {
            const radii = radiiAt(ops, i + 9);
            if (radii) {
              g.save(); g.beginPath(); g.roundRect(x, y, w, h, radii); g.clip();
              g.drawImage(image, x, y, w, h);
              g.restore();
            } else {
              g.drawImage(image, x, y, w, h);
            }
          }
          i += 14;
          break;
        }
        case CLIP: {
          g.save();
          g.beginPath();
          g.rect(ops[i + 1], ops[i + 2], ops[i + 3], ops[i + 4]);
          g.clip();
          this.clips++;
          i += 5;
          break;
        }
        case UNCLIP: {
          if (this.clips > 0) { g.restore(); this.clips--; }
          i += 1;
          break;
        }
        default:
          throw new Error(`clayrb-web: bad opcode ${ops[i]} at ${i}`);
      }
    }
  }
}

function decodeFloats(base64) {
  let bytes;
  if (Uint8Array.fromBase64) {
    bytes = Uint8Array.fromBase64(base64);
  } else {
    const bin = atob(base64);
    bytes = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  }
  // Little-endian, like every platform browsers run on.
  return new Float32Array(bytes.buffer, bytes.byteOffset, bytes.byteLength / 4);
}

function createInput(canvas) {
  const input = document.createElement("textarea");
  input.setAttribute("aria-hidden", "true");
  input.setAttribute("autocomplete", "off");
  input.setAttribute("autocapitalize", "off");
  input.setAttribute("spellcheck", "false");
  input.tabIndex = -1;
  Object.assign(input.style, {
    position: "fixed", left: "0", top: "0", width: "1px", height: "1px", padding: "0", border: "0",
    opacity: "0", resize: "none", overflow: "hidden", pointerEvents: "none", zIndex: "-1",
  });
  canvas.insertAdjacentElement("afterend", input);
  return input;
}

function rgba(ops, i) {
  return `rgba(${ops[i]},${ops[i + 1]},${ops[i + 2]},${ops[i + 3] / 255})`;
}

// [tl, tr, br, bl], or null when all are zero.
function radiiAt(ops, i) {
  const r = [ops[i], ops[i + 1], ops[i + 2], ops[i + 3]];
  return r[0] > 0 || r[1] > 0 || r[2] > 0 || r[3] > 0 ? r : null;
}

function ready(image) {
  if (typeof HTMLImageElement !== "undefined" && image instanceof HTMLImageElement) {
    return image.complete && image.naturalWidth > 0;
  }
  return true;
}

// A border is the area between the element's rounded outline and the same
// outline inset by each side's width: fill both paths with the even-odd
// rule. Handles uneven widths and sides of width 0.
function drawBorder(g, ops, i) {
  const [x, y, w, h] = [ops[i + 1], ops[i + 2], ops[i + 3], ops[i + 4]];
  const [tl, tr, br, bl] = [ops[i + 9], ops[i + 10], ops[i + 11], ops[i + 12]];
  const [left, right, top, bottom] = [ops[i + 13], ops[i + 14], ops[i + 15], ops[i + 16]];
  if (left <= 0 && right <= 0 && top <= 0 && bottom <= 0) return;
  g.fillStyle = rgba(ops, i + 5);
  g.beginPath();
  g.roundRect(x, y, w, h, [tl, tr, br, bl]);
  const iw = w - left - right, ih = h - top - bottom;
  if (iw > 0 && ih > 0) {
    g.roundRect(x + left, y + top, iw, ih, [
      Math.max(0, tl - Math.max(left, top)), Math.max(0, tr - Math.max(right, top)),
      Math.max(0, br - Math.max(right, bottom)), Math.max(0, bl - Math.max(left, bottom)),
    ]);
  }
  g.fill("evenodd");
}

// Loads ruby.wasm (built by `rake web:build`), mounts the app's Ruby files
// at /app, and requires the entry point.
//
//   files: paths of Ruby files relative to `base`, fetched and mounted at
//          /app/<path> so require_relative between them works
//   main:  the entry point, one of `files` (default: the first)
//
// Ruby's stdout goes to console.log, stderr to console.warn.
// Returns the RubyVM (@ruby/wasm-wasi).
export async function boot({
  wasm = "./ruby.wasm",
  base = "./",
  files = [],
  main = files[0],
  runtime = "https://cdn.jsdelivr.net/npm/@ruby/wasm-wasi@2.10.1/dist/esm/index.js",
  wasiShim = "https://cdn.jsdelivr.net/npm/@bjorn3/browser_wasi_shim@0.4.2/dist/index.js",
} = {}) {
  const [{ RubyVM, consolePrinter }, shim] = await Promise.all([import(runtime), import(wasiShim)]);
  const module = WebAssembly.compileStreaming(fetch(wasm));

  const root = new Map();
  await Promise.all(files.map(async (path) => {
    const url = new URL(path, new URL(base, document.baseURI));
    const res = await fetch(url);
    if (!res.ok) throw new Error(`clayrb-web: ${url}: HTTP ${res.status}`);
    const data = new Uint8Array(await res.arrayBuffer());
    const parts = path.split("/").filter((p) => p && p !== ".");
    let dir = root;
    for (const part of parts.slice(0, -1)) {
      if (!dir.has(part)) dir.set(part, new shim.Directory(new Map()));
      dir = dir.get(part).contents;
    }
    dir.set(parts[parts.length - 1], new shim.File(data, { readonly: true }));
  }));

  const wasi = new shim.WASI([], [], [
    new shim.OpenFile(new shim.File([])),
    new shim.OpenFile(new shim.File([])),
    new shim.OpenFile(new shim.File([])),
    new shim.PreopenDirectory("/app", root),
  ], { debug: false });
  const printer = consolePrinter();
  const { vm } = await RubyVM.instantiateModule({
    module: await module,
    wasip1: wasi,
    addToImports: (imports) => printer.addToImports(imports),
    setMemory: (memory) => printer.setMemory(memory),
  });
  globalThis.ClayrbCanvas = ClayrbCanvas;
  vm.eval(`require "/bundle/setup"`);
  if (main) await vm.evalAsync(`require "/app/${main}"`);
  return vm;
}
