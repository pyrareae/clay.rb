// A small Ruby highlighter for the docs: static code blocks and the
// playground editors. Good enough for example code, not a Ruby parser.

const KEYWORDS = new Set(`alias and begin break case class def defined? do else elsif end ensure false
  for if in module next nil not or redo rescue retry return self super then true undef unless until
  when while yield __FILE__ __LINE__ __method__`.split(/\s+/));
const BUILTINS = new Set(`require require_relative include extend prepend attr_reader attr_writer
  attr_accessor private protected public module_function puts p lambda proc raise loop`.split(/\s+/));

// [class, regex]; the first that matches at the cursor wins.
const RULES = [
  ["comment", /#.*/y],
  ["string", /"(?:\\.|#\{[^}]*\}|[^"\\])*"/y],
  ["string", /'(?:\\.|[^'\\])*'/y],
  ["string", /%[wiWIq]?[\[({<](?:[^\])}>\\]|\\.)*[\])}>]/y],
  ["punct", /::/y],
  ["symbol", /:(?:[A-Za-z_]\w*[?!=]?|"(?:\\.|[^"\\])*")/y],
  ["symbol", /[A-Za-z_]\w*[?!]?:(?!:)/y],
  ["ivar", /@@?[A-Za-z_]\w*/y],
  ["ivar", /\$[A-Za-z_]\w*/y],
  ["number", /\d[\d_]*(?:\.\d+)?/y],
  ["constant", /[A-Z]\w*/y],
  ["ident", /[a-z_]\w*[?!]?/y],
  ["space", /\s+/y],
  ["punct", /./y],
];

function escape(text) {
  return text.replace(/[&<>]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;" })[c]);
}

export function highlightRuby(source) {
  let out = "";
  let pos = 0;
  let afterDef = false;
  while (pos < source.length) {
    let cls = "punct";
    let text = source[pos];
    for (const [name, re] of RULES) {
      re.lastIndex = pos;
      const m = re.exec(source);
      if (m && m[0].length) { cls = name; text = m[0]; break; }
    }
    pos += text.length;
    if (cls === "ident") {
      if (afterDef) cls = "fn";
      else if (KEYWORDS.has(text)) cls = "keyword";
      else if (BUILTINS.has(text)) cls = "builtin";
      else cls = null;
    } else if (cls === "space" || cls === "punct") {
      cls = cls === "punct" && afterDef && /[.<=>+\-*\/\[\]!?]/.test(text) ? "fn" : null;
    }
    if (text.trim()) afterDef = text === "def" || (afterDef && (text === "self" || text === "."));
    out += cls ? `<span class="hl-${cls}">${escape(text)}</span>` : escape(text);
  }
  return out;
}

// Highlights every <code class="language-ruby"> under `root` that the
// playground hasn't taken over.
export function highlightAll(root = document) {
  for (const code of root.querySelectorAll("pre > code.language-ruby")) {
    if (code.dataset.highlighted) continue;
    code.innerHTML = highlightRuby(code.textContent);
    code.dataset.highlighted = "1";
  }
}
