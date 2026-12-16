# frozen_string_literal: true

# Builds the guide (docs/**/*.md) into a static site:
#
#   ruby docs/build.rb [OUT]     # default: site/ (rake docs runs this)
#
# The API docs (YARD) go to OUT/api and ruby.wasm to OUT/wasm; the Rakefile
# puts them there.
#
# Markdown is kramdown, plus front matter (title:, nav_title:,
# description:) and fenced code blocks:
#
#   ```ruby               highlighted code
#   ```ruby run           a runnable example drawing on a canvas
#   ```ruby run height=360 norun     ...360px tall, not run until asked
#   ```ruby console       a runnable example with text output only
#
# Links: `[x](layout.md#sizing)` points at the built page;
# `[x](api:Clayrb::Theme)` and `[x](api:Clayrb::UI#layout)` at the API docs.
require "cgi"
require "erb"
require "fileutils"
require "kramdown"
require "yaml"

module DocsSite
  SRC = __dir__
  REPO = "https://github.com/pyrareae/clay.rb"

  # Sidebar order. Every page must be listed here.
  NAV = [
    { title: "Start", pages: %w[index.md] },
    { title: "Guide", pages: %w[guide/layout.md guide/styles.md guide/components.md guide/themes.md
                                guide/signals.md guide/reactive.md guide/hosts.md] },
    { title: "Tutorial", pages: %w[tutorial/index.md tutorial/01-layout.md tutorial/02-theme.md
                                   tutorial/03-model.md tutorial/04-components.md tutorial/05-events.md
                                   tutorial/06-input.md tutorial/07-filters.md tutorial/08-finishing.md] }
  ].freeze

  class Page
    attr_reader :source, :section, :front, :markdown

    def initialize(source, section)
      @source = source
      @section = section
      text = File.read(File.join(SRC, source))
      if text.start_with?("---\n")
        _, yaml, text = text.split(/^---\n/, 3)
        begin
          @front = YAML.safe_load(yaml, symbolize_names: true) || {}
        rescue Psych::SyntaxError => e
          raise "#{source}: bad front matter (quote values containing ': '): #{e.message}"
        end
      else
        @front = {}
      end
      @markdown = text
    end

    def title = front.fetch(:title) { raise "#{source}: front matter needs a title" }
    def nav_title = front[:nav_title] || title
    def description = front[:description]
    def href = source.sub(/\.md\z/, ".html")
    def depth = source.count("/")
    def index? = source == "index.md"
    def playground? = markdown.match?(/^```ruby (run|console)\b/)
  end

  module_function

  def build(out)
    pages = NAV.flat_map { |g| g[:pages].map { |p| Page.new(p, g[:title]) } }
    check_all_listed(pages)
    nav = NAV.map { |g| { title: g[:title], pages: pages.select { |p| p.section == g[:title] } } }
    template = ERB.new(File.read(File.join(SRC, "layout.html.erb")), trim_mode: "<>")

    pages.each_with_index do |page, i|
      root = "../" * page.depth
      body = render_markdown(page, root, pages)
      html = template.result_with_hash(page: page, nav: nav, root: root, body: body,
                                       prev_page: i.positive? ? pages[i - 1] : nil, next_page: pages[i + 1], repo: REPO)
      dest = File.join(out, page.href)
      FileUtils.mkdir_p(File.dirname(dest))
      File.write(dest, html)
    end

    assets = File.join(out, "assets")
    FileUtils.mkdir_p(assets)
    FileUtils.cp(Dir[File.join(SRC, "assets", "*")], assets)
    FileUtils.cp(File.expand_path("../gems/clayrb-web/js/clayrb-web.js", SRC), assets)
    File.write(File.join(out, ".nojekyll"), "")
    pages
  end

  def check_all_listed(pages)
    listed = pages.map(&:source)
    found = Dir.glob("**/*.md", base: SRC)
    missing = found - listed
    raise "not in DocsSite::NAV: #{missing.join(', ')}" unless missing.empty?
  end

  # Fenced blocks are pulled out before kramdown sees the text and put back
  # as HTML after, so kramdown can't touch their contents.
  def render_markdown(page, root, pages)
    blocks = []
    text = page.markdown.gsub(/^```(\w*)([^\n]*)\n(.*?)^```[ \t]*$/m) do
      lang = Regexp.last_match(1)
      args = Regexp.last_match(2).split
      blocks << code_block(lang, args, Regexp.last_match(3), page)
      "\n\nCODEBLOCK#{blocks.size - 1}\n\n"
    end
    html = Kramdown::Document.new(text, input: "kramdown", auto_ids: true, hard_wrap: false,
                                        syntax_highlighter: nil).to_html
    html = html.gsub(%r{<p>CODEBLOCK(\d+)</p>}) { blocks[Regexp.last_match(1).to_i] }
    html = rewrite_links(html, page, root, pages)
    add_anchors(html)
  end

  def code_block(lang, args, code, page)
    escaped = CGI.escapeHTML(code)
    lang_class = lang.empty? ? "" : %( class="language-#{lang}")
    mode = (args & %w[run console]).first
    return "<pre><code#{lang_class}>#{escaped}</code></pre>" unless mode
    raise "#{page.source}: only ruby blocks can run" unless lang == "ruby"

    height = args.find { |a| a.start_with?("height=") }&.split("=", 2)&.last || "260"
    attrs = { "data-mode" => mode == "run" ? "canvas" : "console", "data-height" => height }
    attrs["data-autorun"] = "false" if args.include?("norun")
    attr_html = attrs.map { |k, v| %(#{k}="#{CGI.escapeHTML(v)}") }.join(" ")
    %(<div class="playground" #{attr_html}><pre><code class="language-ruby">#{escaped}</code></pre></div>)
  end

  def rewrite_links(html, page, root, pages)
    html.gsub(/href="([^"]+)"/) do
      href = CGI.unescapeHTML(Regexp.last_match(1))
      %(href="#{CGI.escapeHTML(resolve_link(href, page, root, pages))}")
    end
  end

  def resolve_link(href, page, root, pages)
    if href.start_with?("api:")
      api_link(href.delete_prefix("api:"), root)
    elsif href.match?(%r{\A[a-z]+://}) || href.start_with?("#", "mailto:")
      href
    elsif (m = href.match(/\A([^#]+\.md)(#.*)?\z/))
      target = File.expand_path(m[1], "/#{File.dirname(page.source)}").delete_prefix("/")
      raise "#{page.source}: broken link #{href}" unless pages.any? { |p| p.source == target }

      "#{root}#{target.sub(/\.md\z/, '.html')}#{m[2]}"
    else
      href
    end
  end

  # api:Clayrb::Theme -> api/Clayrb/Theme.html
  # api:Clayrb::UI#layout -> api/Clayrb/UI.html#layout-instance_method
  # api:Clayrb::Sizing.grow -> api/Clayrb/Sizing.html#grow-instance_method... (class methods: -class_method)
  def api_link(ref, root)
    path, sep, meth = ref.partition(/[#.]/)
    url = "#{root}api/#{path.split('::').join('/')}.html"
    return url if sep.empty?

    "#{url}##{meth}-#{sep == '#' ? 'instance' : 'class'}_method"
  end

  def add_anchors(html)
    html.gsub(%r{<(h[23]) id="([^"]+)">(.*?)</\1>}m) do
      tag, id, inner = Regexp.last_match.captures
      %(<#{tag} id="#{id}">#{inner}<a class="anchor" href="##{id}" aria-label="Link to this section">#</a></#{tag}>)
    end
  end
end

# ERB helper for templates.
def h(text) = CGI.escapeHTML(text.to_s)

DocsSite.build(File.expand_path(ARGV[0] || "../site", ARGV[0] ? Dir.pwd : __dir__)) if $PROGRAM_NAME == __FILE__
