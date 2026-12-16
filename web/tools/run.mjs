// Runs a Ruby file inside ruby.wasm under Node, the way the browser does
// (same WASI shim, same /bundle), for smoke tests and benchmarks:
//
//   node web/tools/run.mjs web/dist/ruby.wasm bench/web_bench.rb [args...]
//
// The repository's examples/, bench/ and web/demos/ are mounted at /app
// (e.g. /app/bench/web_bench.rb). There's no DOM: scripts that need one
// (Clayrb::Web.window) won't work here. Needs `npm install` in web/.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { RubyVM, consolePrinter } from "@ruby/wasm-wasi";
import { WASI, File, OpenFile, Directory, PreopenDirectory } from "@bjorn3/browser_wasi_shim";

const repo = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const [wasmPath, script, ...args] = process.argv.slice(2);
if (!wasmPath || !script) {
  console.error("usage: node web/tools/run.mjs RUBY_WASM SCRIPT.rb [args...]");
  process.exit(2);
}

function mount(dir) {
  const contents = new Map();
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) contents.set(entry.name, mount(full));
    else if (entry.isFile()) contents.set(entry.name, new File(fs.readFileSync(full), { readonly: true }));
  }
  return new Directory(contents);
}
const root = new Map([
  ["examples", mount(path.join(repo, "examples"))],
  ["bench", mount(path.join(repo, "bench"))],
  ["web", new Directory(new Map([["demos", mount(path.join(repo, "web/demos"))]]))],
]);

const wasi = new WASI(["ruby", ...args], [], [
  new OpenFile(new File([])), new OpenFile(new File([])), new OpenFile(new File([])),
  new PreopenDirectory("/app", root),
], { debug: false });
const printer = consolePrinter({ stdout: (s) => process.stdout.write(s), stderr: (s) => process.stderr.write(s) });
const module = await WebAssembly.compile(fs.readFileSync(wasmPath));
const { vm } = await RubyVM.instantiateModule({
  module, wasip1: wasi, args: ["ruby", "-e_=0", ...args],
  addToImports: (i) => printer.addToImports(i), setMemory: (m) => printer.setMemory(m),
});
vm.eval(`require "/bundle/setup"; ARGV.replace(${JSON.stringify(args)})`);
const rel = path.relative(repo, path.resolve(script));
await vm.evalAsync(`require "/app/${rel}"`);
