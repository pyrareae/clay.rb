// Runnable examples for the clayrb docs.
//
// The build turns ```ruby run``` blocks into
//   <div class="playground" data-mode="canvas|console" data-height="260">
//     <pre><code class="language-ruby">source</code></pre>
//   </div>
// and this script turns each into an editor, a canvas and an output pane.
// One ruby.wasm VM per page (with clayrb packed in) runs them all; see
// playground.rb for the Ruby side.
import { ClayrbCanvas } from "./clayrb-web.js";
import { highlightRuby, highlightAll } from "./highlight.js";

const RUNTIME = "https://cdn.jsdelivr.net/npm/@ruby/wasm-wasi@2.10.1/dist/esm/index.js";
const WASI_SHIM = "https://cdn.jsdelivr.net/npm/@bjorn3/browser_wasi_shim@0.4.2/dist/index.js";
const assets = new URL(".", import.meta.url);
const root = new URL("..", assets);

// --- the VM -------------------------------------------------------------

let vmPromise = null;
let active = null; // the example Ruby output goes to

function getVM() {
  vmPromise ??= bootVM().catch((e) => {
    vmPromise = null;
    throw e;
  });
  return vmPromise;
}

// ruby.wasm is ~27 MB, ~8 MB gzipped. Pages hosts don't all compress .wasm,
// so the build ships ruby.wasm.gz and it's inflated here.
async function fetchWasm() {
  if ("DecompressionStream" in globalThis) {
    const gz = await fetch(new URL("wasm/ruby.wasm.gz", root));
    if (gz.ok) {
      const body = gz.body.pipeThrough(new DecompressionStream("gzip"));
      return WebAssembly.compileStreaming(new Response(body, { headers: { "Content-Type": "application/wasm" } }));
    }
  }
  const res = await fetch(new URL("wasm/ruby.wasm", root));
  if (!res.ok) throw new Error(`ruby.wasm: HTTP ${res.status} (run \`rake docs\` with web/dist built)`);
  return WebAssembly.compileStreaming(res);
}

async function bootVM() {
  const [{ RubyVM, consolePrinter }, shim, module, prelude] = await Promise.all([
    import(RUNTIME),
    import(WASI_SHIM),
    fetchWasm(),
    fetch(new URL("playground.rb", assets)).then((r) => r.arrayBuffer()),
  ]);
  const docs = new Map([["playground.rb", new shim.File(new Uint8Array(prelude), { readonly: true })]]);
  const wasi = new shim.WASI([], [], [
    new shim.OpenFile(new shim.File([])),
    new shim.OpenFile(new shim.File([])),
    new shim.OpenFile(new shim.File([])),
    new shim.PreopenDirectory("/docs", docs),
  ], { debug: false });
  const printer = consolePrinter({
    stdout: (text) => (active ? active.print(text, "out") : console.log(text)),
    stderr: (text) => (active ? active.print(text, "err") : console.warn(text)),
  });
  const { vm } = await RubyVM.instantiateModule({
    module,
    wasip1: wasi,
    addToImports: (imports) => printer.addToImports(imports),
    setMemory: (memory) => printer.setMemory(memory),
  });
  globalThis.ClayrbCanvas = ClayrbCanvas;
  vm.eval(`require "/bundle/setup"; require "/docs/playground.rb"`);
  return vm;
}

// Calls Playground.<method>(id, code, canvas) without quoting anything into
// Ruby source.
function callRuby(vm, method, args) {
  globalThis.__clayrbPlayground = args;
  try {
    vm.eval(`a = JS.global[:__clayrbPlayground]
             Playground.${method}(a[:id].to_s, a[:code].to_s, a[:canvas])`);
  } finally {
    delete globalThis.__clayrbPlayground;
  }
}

// --- the editor -----------------------------------------------------------

// A textarea over a highlighted <pre>: same font, same wrapping, the
// textarea's text transparent so only its caret and selection show.
class Editor {
  constructor(source, { onRun, onChange }) {
    this.el = div("pg-editor");
    const inner = div("pg-code");
    this.pre = document.createElement("pre");
    this.pre.setAttribute("aria-hidden", "true");
    this.input = document.createElement("textarea");
    Object.assign(this.input, { spellcheck: false, autocomplete: "off", autocapitalize: "off" });
    this.input.setAttribute("aria-label", "Example code (Ctrl+Enter runs it)");
    this.input.value = source;
    inner.append(this.pre, this.input);
    this.el.append(inner);
    this.input.addEventListener("input", () => {
      this.refresh();
      onChange?.();
    });
    this.input.addEventListener("keydown", (e) => this.keydown(e, onRun));
    this.refresh();
  }

  get value() { return this.input.value; }

  set value(text) {
    this.input.value = text;
    this.refresh();
  }

  refresh() {
    // The trailing newline keeps the <pre> as tall as a textarea ending in one.
    this.pre.innerHTML = highlightRuby(this.input.value) + "\n";
  }

  keydown(e, onRun) {
    const t = this.input;
    if (e.key === "Enter" && (e.ctrlKey || e.metaKey)) {
      e.preventDefault();
      onRun?.();
    } else if (e.key === "Tab" && !e.altKey && !e.ctrlKey && !e.metaKey) {
      e.preventDefault();
      if (e.shiftKey) this.outdent();
      else insert(t, "  ");
    } else if (e.key === "Escape") {
      t.blur();
    } else if (e.key === "Enter" && !e.shiftKey) {
      const lineStart = t.value.lastIndexOf("\n", t.selectionStart - 1) + 1;
      const line = t.value.slice(lineStart, t.selectionStart);
      let indent = line.match(/^\s*/)[0];
      if (/(\bdo(\s*\|[^|]*\|)?|\{(\s*\|[^|]*\|)?|^\s*(def|class|module|if|unless|else|elsif|when|begin|case)\b.*)\s*$/.test(line)) indent += "  ";
      e.preventDefault();
      insert(t, "\n" + indent);
    }
  }

  outdent() {
    const t = this.input;
    const start = t.value.lastIndexOf("\n", t.selectionStart - 1) + 1;
    if (t.value.startsWith("  ", start)) {
      const [s, end] = [t.selectionStart, t.selectionEnd];
      t.setSelectionRange(start, start + 2);
      insert(t, "");
      t.setSelectionRange(Math.max(start, s - 2), Math.max(start, end - 2));
    }
  }
}

// Inserts text at the selection, keeping the browser's undo history.
function insert(textarea, text) {
  if (!document.execCommand?.("insertText", false, text)) {
    textarea.setRangeText(text, textarea.selectionStart, textarea.selectionEnd, "end");
    textarea.dispatchEvent(new Event("input"));
  }
}

function div(cls) {
  const el = document.createElement("div");
  el.className = cls;
  return el;
}

function button(label, title) {
  const b = document.createElement("button");
  b.type = "button";
  b.textContent = label;
  if (title) b.title = title;
  return b;
}

// --- examples -------------------------------------------------------------

let nextId = 0;
const COLLAPSE_LINES = 40;

class Example {
  constructor(el) {
    this.el = el;
    this.id = `example-${++nextId}`;
    this.mode = el.dataset.mode || "canvas";
    this.height = Number(el.dataset.height || 260);
    this.original = el.querySelector("code").textContent.replace(/\n$/, "");
    this.ran = false;
    this.build();
  }

  build() {
    const el = this.el;
    el.textContent = "";
    el.classList.add("pg-ready");

    const bar = div("pg-bar");
    this.runButton = button("▶ Run", "Run (Ctrl+Enter in the editor)");
    this.resetButton = button("Reset", "Restore the original code");
    this.resetButton.hidden = true;
    this.status = document.createElement("span");
    this.status.className = "pg-status";
    bar.append(this.runButton, this.resetButton, this.status);
    // Long programs (the tutorial's) start collapsed, so the result isn't
    // a long scroll away from the text about it.
    const lines = this.original.split("\n").length;
    if (lines > COLLAPSE_LINES) {
      this.expandButton = button(`Show all ${lines} lines`);
      this.expandButton.className = "pg-expand";
      this.expandButton.addEventListener("click", () => {
        const collapsed = this.editor.el.classList.toggle("collapsed");
        this.expandButton.textContent = collapsed ? `Show all ${lines} lines` : "Collapse code";
      });
      bar.insertBefore(this.expandButton, this.status);
    }

    this.editor = new Editor(this.original, {
      onRun: () => this.run(),
      onChange: () => (this.resetButton.hidden = this.editor.value === this.original),
    });
    this.runButton.addEventListener("click", () => this.run());
    this.resetButton.addEventListener("click", () => {
      this.editor.value = this.original;
      this.resetButton.hidden = true;
      this.run();
    });

    this.output = document.createElement("pre");
    this.output.className = "pg-output";
    this.output.hidden = this.mode === "canvas";
    this.output.setAttribute("aria-live", "polite");

    if (this.expandButton) this.editor.el.classList.add("collapsed");
    el.append(this.editor.el, bar);
    if (this.mode === "canvas") {
      this.stage = div("pg-stage");
      this.stage.style.height = `${this.height}px`;
      this.stage.addEventListener("focusin", () => this.stage.classList.add("focused"));
      this.stage.addEventListener("focusout", () => this.stage.classList.remove("focused"));
      this.hint = div("pg-hint");
      this.stage.append(this.hint);
      this.setHint("Run the example to see it here");
      el.append(this.stage);
    }
    el.append(this.output);
    // Output from event handlers and timers goes to the example last used.
    for (const type of ["pointerdown", "keydown", "focusin"]) {
      el.addEventListener(type, () => (active = this), true);
    }
  }

  setHint(text) {
    if (!this.hint) return;
    this.hint.textContent = text;
    this.hint.hidden = !text;
  }

  print(text, stream) {
    const span = document.createElement("span");
    if (stream === "err") span.className = "pg-err";
    span.textContent = text.endsWith("\n") ? text : text + "\n";
    this.output.append(span);
    this.output.hidden = false;
    this.output.scrollTop = this.output.scrollHeight;
  }

  async run() {
    this.ran = true;
    this.runButton.disabled = true;
    this.output.textContent = "";
    this.output.hidden = this.mode === "canvas";
    let canvas = null;
    if (this.stage) {
      // A fresh canvas every run: no state or listeners carried over.
      this.stage.querySelector("canvas")?.remove();
      canvas = document.createElement("canvas");
      canvas.setAttribute("aria-label", "Example output");
      this.stage.prepend(canvas);
    }
    try {
      if (!vmPromise) this.status.textContent = "loading Ruby…";
      this.setHint(vmPromise ? "" : "Loading Ruby (ruby.wasm, ~8 MB, cached after the first page)…");
      const vm = await getVM();
      this.status.textContent = "";
      this.setHint("");
      active = this;
      const t0 = performance.now();
      callRuby(vm, "run", { id: this.id, code: this.editor.value, canvas });
      const ms = Math.round(performance.now() - t0);
      this.status.textContent = `ran in ${ms} ms`;
      if (this.mode === "console" && !this.output.textContent) this.print("(no output)", "out");
    } catch (e) {
      this.status.textContent = "";
      this.setHint("");
      this.print(`${e.message ?? e}`, "err");
      console.error(e);
    } finally {
      this.runButton.disabled = false;
      this.runButton.textContent = "▶ Run";
    }
  }
}

function init() {
  highlightAll();
  const examples = [...document.querySelectorAll(".playground")].map((el) => new Example(el));
  if (!examples.length) return;
  // Run examples as they scroll into view (the first one boots Ruby).
  const io = new IntersectionObserver((entries) => {
    for (const entry of entries) {
      if (!entry.isIntersecting) continue;
      const ex = examples.find((x) => x.el === entry.target);
      io.unobserve(entry.target);
      if (ex && !ex.ran && ex.el.dataset.autorun !== "false") ex.run();
    }
  }, { rootMargin: "200px 0px" });
  for (const ex of examples) io.observe(ex.el);
}

if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", init);
else init();
