# frozen_string_literal: true

require "etc"

# Plain-Ruby model for the file browser: no clay, no renderer. Everything here
# is unit tested in test/integration/file_browser_test.rb.
module FileBrowser
  # Human-readable formatting helpers.
  module Format
    UNITS = %w[B KiB MiB GiB TiB PiB].freeze

    module_function

    def size(bytes)
      return "-" if bytes.nil?
      return "#{bytes} B" if bytes < 1024

      value = bytes.to_f
      unit = 0
      while value >= 1024 && unit < UNITS.size - 1
        value /= 1024
        unit += 1
      end
      value >= 100 ? "#{value.round} #{UNITS[unit]}" : format("%.1f %s", value, UNITS[unit])
    end

    # "Permission denied @ dir_initialize - /some/long/path" -> "Permission denied".
    # The path part is one unbreakable word, which clay can't wrap: it would
    # force the panel wider than the window.
    def error(e) = scrub(e.message).sub(/ @ .*\z/m, "")

    def time(t) = t ? t.strftime("%Y-%m-%d %H:%M") : "-"

    def full_time(t) = t ? t.strftime("%Y-%m-%d %H:%M:%S %z") : "-"

    TYPE_CHARS = { "directory" => "d", "link" => "l", "characterSpecial" => "c", "blockSpecial" => "b",
                   "fifo" => "p", "socket" => "s" }.freeze

    # ls-style permission string, e.g. "drwxr-xr-x", "-rwsr-xr-x", "drwxrwxrwt".
    def mode(mode, ftype = "file")
      out = +TYPE_CHARS.fetch(ftype, "-")
      [[6, 0o4000, "s"], [3, 0o2000, "s"], [0, 0o1000, "t"]].each do |shift, special, char|
        bits = (mode >> shift) & 7
        out << (bits & 4 != 0 ? "r" : "-")
        out << (bits & 2 != 0 ? "w" : "-")
        exec = bits & 1 != 0
        out << if mode & special != 0
                 exec ? char : char.upcase
               else
                 exec ? "x" : "-"
               end
      end
      out
    end

    # Valid UTF-8 copy of a name/path from the filesystem (which can hold any
    # bytes), so String methods like #downcase and regexps don't raise.
    # Only for display and matching - keep the raw string for file access.
    def scrub(str, replacement = "?")
      s = str.dup.force_encoding(Encoding::UTF_8)
      s.valid_encoding? ? s : s.scrub(replacement)
    end

    # C0, DEL, C1, and bidi embedding/override/isolate controls (which can
    # make a name display reversed, e.g. "exe.txt" shown as "txt.exe").
    UNPRINTABLE = /[\u0000-\u001f\u007f-\u009f\u202a-\u202e\u2066-\u2069]/

    # Makes arbitrary file names / contents safe to draw: valid UTF-8, no
    # control characters, tabs expanded.
    def printable(str, tab: 4)
      s = scrub(str)
      s = s.gsub("\t", " " * tab) if s.include?("\t")
      s.gsub(UNPRINTABLE, "?")
    end
  end

  # What a file is, for icons and previews.
  module Category
    IMAGE = %w[png jpg jpeg bmp gif qoi tga psd hdr pic pnm ppm pgm dds ktx astc].freeze
    TEXT = %w[txt md markdown rst log csv tsv json yaml yml toml ini cfg conf xml html htm css
              rb py js ts c h cc cpp hpp rs go java kt sh bash zsh fish lua pl sql gemspec lock].freeze
    ARCHIVE = %w[zip tar gz tgz bz2 xz zst 7z rar rpm deb gem jar].freeze
    AUDIO = %w[mp3 ogg flac wav opus m4a].freeze
    VIDEO = %w[mp4 mkv webm avi mov].freeze
    TEXT_NAMES = %w[Makefile Rakefile Gemfile Dockerfile LICENSE README COPYING CHANGELOG].freeze
    # Images raylib's LoadTexture can decode in the bundled build.
    # raylib-bindings ships raylib with its default config, which leaves JPG,
    # TGA and PSD decoding disabled.
    LOADABLE_IMAGES = %w[png bmp gif qoi hdr pic pnm ppm pgm].freeze

    module_function

    def of(name, directory: false, executable: false)
      return :directory if directory

      ext = extension(name)
      return :image if IMAGE.include?(ext)
      return :text if TEXT.include?(ext) || TEXT_NAMES.include?(name)
      return :archive if ARCHIVE.include?(ext)
      return :audio if AUDIO.include?(ext)
      return :video if VIDEO.include?(ext)
      return :executable if executable

      :file
    end

    def loadable_image?(name) = LOADABLE_IMAGES.include?(extension(name))

    def extension(name) = File.extname(Format.scrub(name)).delete_prefix(".").downcase
  end

  # One directory entry. Display strings are formatted once, at scan time, so
  # drawing thousands of rows doesn't re-format every frame. `name`/`path` are
  # the raw bytes from the filesystem (maybe not valid UTF-8) and are only
  # used for file access; `key` is a scrubbed, downcased name for sorting
  # and typeahead.
  class Entry
    attr_reader :name, :path, :lstat, :stat, :error, :link_target, :category,
                :display_name, :key, :size_label, :mtime_label

    def initialize(dir, name)
      @name = name
      @path = File.join(dir, name)
      @display_name = Format.printable(name)
      @key = Format.scrub(name, "\uFFFD").downcase
      begin
        @lstat = File.lstat(@path)
      rescue SystemCallError => e
        @error = Format.error(e)
      end
      if @lstat&.symlink?
        begin
          @link_target = File.readlink(@path)
        rescue SystemCallError => e
          @error = Format.error(e)
        end
        begin
          @stat = File.stat(@path)
        rescue SystemCallError => e
          @broken = true
          @error ||= "broken link: #{Format.error(e)}"
        end
      else
        @stat = @lstat
      end
      @category = Category.of(name, directory: directory?, executable: executable?)
      @size_label = directory? ? "" : Format.size(size)
      @mtime_label = Format.time(mtime)
    end

    def directory? = @stat&.directory? || false
    def symlink? = @lstat&.symlink? || false
    def broken_link? = @broken || false
    def file? = @stat&.file? || false
    def size = (@stat || @lstat)&.size
    def mtime = (@stat || @lstat)&.mtime
    def hidden? = @name.start_with?(".")

    def executable?
      st = @stat
      !!(st&.file? && st.mode & 0o111 != 0)
    end
  end

  # A scanned directory: entries plus any error reading it.
  class Listing
    SORT_KEYS = %i[name size mtime].freeze

    attr_reader :path, :error, :entries, :scan_ms

    def initialize(path, show_hidden: false, sort: :name, reverse: false)
      @path = File.expand_path(path)
      @show_hidden = show_hidden
      @sort = sort
      @reverse = reverse
      @all = []
      @error = nil
      t = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      begin
        @all = Dir.children(@path).map { |name| Entry.new(@path, name) }
      rescue SystemCallError => e
        @error = Format.error(e)
      end
      @scan_ms = (Process.clock_gettime(Process::CLOCK_MONOTONIC) - t) * 1000
      refresh
    end

    attr_reader :sort, :reverse

    def show_hidden? = @show_hidden

    def show_hidden=(on)
      @show_hidden = on
      refresh
    end

    # Clicking the active column flips direction; another column sorts by it.
    def sort_by!(key)
      raise ArgumentError, "sort key must be one of #{SORT_KEYS.join(', ')}" unless SORT_KEYS.include?(key)

      if key == @sort
        @reverse = !@reverse
      else
        @sort = key
        @reverse = false
      end
      refresh
    end

    def size = @entries.size
    def [](i) = @entries[i]
    def empty? = @entries.empty?
    def index_of(name) = @entries.index { |e| e.name == name }
    attr_reader :directory_count
    def total_bytes = @entries.sum { |e| e.file? ? e.size.to_i : 0 }

    private

    # Directories always come first; the sort key (and direction) applies
    # within each group. Ties fall back to the case-insensitive name.
    def refresh
      visible = @show_hidden ? @all : @all.reject(&:hidden?)
      sorted = visible.sort_by do |e|
        primary = case @sort
                  when :size then e.directory? ? 0 : e.size.to_i
                  when :mtime then e.mtime.to_f
                  else 0
                  end
        [primary, e.key, e.name]
      end
      sorted.reverse! if @reverse
      dirs, files = sorted.partition(&:directory?)
      @entries = dirs + files
      @directory_count = dirs.size
    end
  end

  # Navigation + selection + scroll state over a Listing. The list scrolls in
  # whole layout units; `row_height` and `view_height` come from the view.
  class Browser
    attr_reader :listing, :selected, :scroll_y, :history, :row_height, :view_height

    def initialize(path, row_height: 1, view_height: 10, show_hidden: false)
      @row_height = row_height
      @view_height = view_height
      @show_hidden = show_hidden
      @selected = 0
      @scroll_y = 0.0
      @remembered = {} # dir path -> last selected name
      @history = []
      navigate(path)
    end

    def path = @listing.path
    def entries = @listing.entries
    def size = @listing.size
    def selected_entry = @listing[@selected]

    def navigate(path, select: nil)
      path = File.expand_path(path)
      @remembered[@listing.path] = selected_entry&.name if @listing
      sort = @listing ? [@listing.sort, @listing.reverse] : [:name, false]
      @listing = Listing.new(path, show_hidden: @show_hidden, sort: sort[0], reverse: sort[1])
      @history << path
      @history.shift while @history.size > 50
      name = select || @remembered[path]
      @selected = (name && @listing.index_of(name)) || 0
      @scroll_y = 0.0
      ensure_visible
      self
    end

    def reload = navigate(path, select: selected_entry&.name)

    def parent
      return self if path == "/"

      navigate(File.dirname(path), select: File.basename(path))
    end

    # Opens the selected directory. Returns true if it navigated.
    def open_selected
      entry = selected_entry
      return false unless entry&.directory?

      navigate(entry.path)
      true
    end

    def select(index)
      return if size.zero?

      @selected = index.clamp(0, size - 1)
      ensure_visible
    end

    def move(delta) = select(@selected + delta)
    def page(direction) = move(direction * [visible_rows - 1, 1].max)
    def home = select(0)
    def end! = select(size - 1)

    # Jump to the next entry whose name starts with `prefix` (typeahead).
    def find_prefix(prefix)
      return false if prefix.empty? || size.zero?

      down = Format.scrub(prefix, "\uFFFD").downcase
      idx = (0...size).map { |i| (@selected + i) % size }.find { |i| entries[i].key.start_with?(down) }
      select(idx) if idx
      !idx.nil?
    end

    def show_hidden? = @show_hidden

    def toggle_hidden
      @show_hidden = !@show_hidden
      name = selected_entry&.name
      @listing.show_hidden = @show_hidden
      @selected = (name && @listing.index_of(name)) || 0
      clamp_scroll
      ensure_visible
    end

    def sort_by!(key)
      name = selected_entry&.name
      @listing.sort_by!(key)
      @selected = (name && @listing.index_of(name)) || 0
      ensure_visible
    end

    def scroll_by(dy)
      @scroll_y += dy
      clamp_scroll
    end

    def content_height = size * @row_height
    def max_scroll = [content_height - @view_height, 0].max
    def visible_rows = (@view_height / @row_height).floor

    # Range of entry indexes intersecting the viewport (virtualized rows).
    def visible_range
      return (0...0) if size.zero?

      first = (@scroll_y / @row_height).floor.clamp(0, size - 1)
      last = ((@scroll_y + @view_height) / @row_height).ceil.clamp(first + 1, size)
      first...last
    end

    def view_height=(h)
      @view_height = h
      clamp_scroll
    end

    def row_height=(h)
      @row_height = h
      clamp_scroll
    end

    def ensure_visible
      top = @selected * @row_height
      bottom = top + @row_height
      if top < @scroll_y
        @scroll_y = top.to_f
      elsif bottom > @scroll_y + @view_height
        @scroll_y = (bottom - @view_height).to_f
      end
      clamp_scroll
    end

    # Breadcrumb segments: [[label, path], ...] from "/" down to cwd.
    # Split as bytes: String#split raises on invalid UTF-8. Cached per path:
    # the view and click handling ask for them every frame.
    def breadcrumbs
      return @breadcrumbs[1] if @breadcrumbs && @breadcrumbs[0].equal?(path)

      @breadcrumbs = [path, build_breadcrumbs]
      @breadcrumbs[1]
    end

    private

    def build_breadcrumbs
      parts = path.b.split("/").reject(&:empty?).map { |p| p.force_encoding(path.encoding) }
      acc = ""
      [["/", "/"]] + parts.map { |p| [Format.printable(p), (acc = "#{acc}/#{p}")] }.freeze
    end

    def clamp_scroll
      @scroll_y = @scroll_y.clamp(0, max_scroll).to_f
    end
  end

  # Header-only image dimension sniffing, so file info and terminal mode don't
  # need a GPU. Returns [width, height] or nil.
  module ImageInfo
    module_function

    def dimensions(path)
      File.open(path, "rb") do |f|
        head = f.read(32) || ""
        if head.start_with?("\x89PNG\r\n\x1a\n".b) && head.bytesize >= 24
          head[16, 8].unpack("NN")
        elsif head.start_with?("GIF8")
          head[6, 4].unpack("vv")
        elsif head.start_with?("BM") && head.bytesize >= 26
          w, h = head[18, 8].unpack("l<l<")
          [w, h.abs]
        elsif head.start_with?("qoif")
          head[4, 8].unpack("NN")
        elsif head.start_with?("\xFF\xD8".b)
          f.seek(2)
          jpeg(f)
        end
      end
    rescue SystemCallError, IOError
      nil
    end

    SOF = [0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF].freeze

    def jpeg(f)
      loop do
        byte = f.readbyte
        next unless byte == 0xFF

        marker = f.readbyte
        marker = f.readbyte while marker == 0xFF
        next if marker == 0xD8 || marker.between?(0xD0, 0xD7) || marker == 0x01

        len = f.read(2)&.unpack1("n") or return nil
        if SOF.include?(marker)
          data = f.read(5) or return nil
          h, w = data[1, 4].unpack("nn")
          return [w, h]
        end
        f.seek(len - 2, IO::SEEK_CUR)
      end
    rescue EOFError
      nil
    end
  end

  # What the preview pane shows for an entry.
  class Preview
    MAX_LINES = 400
    SNIFF_BYTES = 64 * 1024
    MAX_LINE_CHARS = 400

    attr_reader :kind, :entry, :lines, :truncated, :message, :dimensions, :line_count

    # kind: :image, :text, :directory, :none, :error
    def self.for(entry)
      new(entry)
    end

    def initialize(entry)
      @entry = entry
      @lines = []
      build
    rescue SystemCallError, IOError => e
      @kind = :error
      @message = Format.error(e)
    end

    def image? = @kind == :image
    def text? = @kind == :text

    private

    def build
      e = @entry
      if e.error && !e.stat
        @kind = :error
        @message = e.error
      elsif e.directory?
        @kind = :directory
        @message = directory_summary
      elsif !e.file?
        @kind = :none
        @message = "Special file (#{e.stat.ftype})"
      elsif e.category == :image
        @kind = :image
        @dimensions = ImageInfo.dimensions(e.path)
        @message = Category.loadable_image?(e.name) ? nil : "Format not supported by the image loader"
      else
        sniff_text
      end
    end

    def directory_summary
      n = Dir.children(@entry.path).size
      "Directory with #{n} #{n == 1 ? 'entry' : 'entries'}"
    rescue SystemCallError => e
      "Directory (#{Format.error(e)})"
    end

    def sniff_text
      data = File.open(@entry.path, "rb") { |f| f.read(SNIFF_BYTES) } || +""
      if data.include?("\0") || binary?(data)
        @kind = :none
        @message = "Binary file - no preview"
        return
      end
      @kind = :text
      raw = data.split("\n", -1)
      raw.pop if raw.last == "" # trailing newline
      # Read to the end? (A file exactly SNIFF_BYTES long fills the buffer but
      # isn't cut off.)
      whole = data.bytesize < SNIFF_BYTES || @entry.size.to_i <= data.bytesize
      @truncated = !whole || raw.size > MAX_LINES
      @lines = raw.first(MAX_LINES).map do |line|
        line = Format.printable(line.chomp("\r"))
        line.length > MAX_LINE_CHARS ? "#{line[0, MAX_LINE_CHARS]}..." : line
      end
      @line_count = whole ? Preview.line_count(data) : count_lines
    end

    def binary?(data)
      s = data.dup.force_encoding(Encoding::UTF_8)
      return false if s.valid_encoding?

      # Tolerate a few bad bytes (Latin-1 text, a multibyte char cut off at
      # the sniff boundary); mostly-invalid data is binary.
      s.scrub("�").count("�") > [s.bytesize / 100, 4].max
    end

    MAX_COUNT_BYTES = 32 * 1024 * 1024

    # Lines in `data`: one per "\n", plus an unterminated last line.
    def self.line_count(data)
      n = data.count("\n")
      data.empty? || data.end_with?("\n") ? n : n + 1
    end

    # Same count for the whole file, streamed; nil when the file is too big to
    # count on the UI thread.
    def count_lines
      return nil if @entry.size.to_i > MAX_COUNT_BYTES

      n = 0
      last = nil
      File.open(@entry.path, "rb") do |f|
        while (chunk = f.read(1 << 20))
          n += chunk.count("\n")
          last = chunk[-1]
        end
      end
      last.nil? || last == "\n" ? n : n + 1
    end
  end

  # Ordered [label, value] rows for the info panel.
  module FileInfo
    module_function

    def rows(entry, preview = nil)
      return [] unless entry

      rows = [["Name", entry.display_name], ["Path", Format.printable(entry.path)]]
      rows << ["Type", type_label(entry)]
      st = entry.stat || entry.lstat
      if st
        rows << ["Size", entry.directory? ? "-" : "#{Format.size(st.size)} (#{st.size} bytes)"]
        ftype = entry.symlink? ? "link" : st.ftype
        rows << ["Mode", "#{Format.mode(st.mode, ftype)}  #{format('%04o', st.mode & 0o7777)}"]
        rows << ["Owner", "#{user(st.uid)} (#{st.uid}) / #{group(st.gid)} (#{st.gid})"]
        rows << ["Modified", Format.full_time(st.mtime)]
        rows << ["Changed", Format.full_time(st.ctime)]
      end
      rows << ["Link", "#{Format.printable(entry.link_target.to_s)}#{' (broken)' if entry.broken_link?}"] if entry.symlink?
      if preview&.image? && preview.dimensions
        rows << ["Image", "#{preview.dimensions[0]} x #{preview.dimensions[1]} px"]
      end
      rows << ["Lines", preview.line_count.to_s] if preview&.text? && preview.line_count
      rows << ["Error", entry.error] if entry.error
      rows
    end

    def type_label(entry)
      return "broken symlink" if entry.broken_link?

      base = entry.category == :file ? "file" : entry.category.to_s
      entry.symlink? ? "symlink to #{entry.directory? ? 'directory' : base}" : base
    end

    def user(uid)
      @users ||= {}
      @users.fetch(uid) { @users[uid] = (Etc.getpwuid(uid)&.name rescue nil) || "?" } # rubocop:disable Style/RescueModifier
    end

    def group(gid)
      @groups ||= {}
      @groups.fetch(gid) { @groups[gid] = (Etc.getgrgid(gid)&.name rescue nil) || "?" } # rubocop:disable Style/RescueModifier
    end
  end
end
