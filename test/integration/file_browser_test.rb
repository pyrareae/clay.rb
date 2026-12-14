# frozen_string_literal: true

require_relative "test_helper"
require "tmpdir"
require "open3"
require "timeout"
require_relative "../../examples/file_browser/terminal_main"

# Model tests for examples/file_browser (plain Ruby, no window) plus headless
# layout tests driving the whole app through the terminal renderer.
module FileBrowserFixture
  PNG = "\x89PNG\r\n\x1a\n".b + [13].pack("N") + "IHDR" + [640, 480].pack("NN") + "\x08\x06\x00\x00\x00".b
  GIF = "GIF89a".b + [32, 16].pack("vv") + "\x00".b * 8
  BMP = "BM".b + "\x00".b * 16 + [100, -50].pack("l<l<") + "\x00".b * 8
  QOI = "qoif".b + [7, 9].pack("NN") + "\x04\x00".b
  JPEG = "\xFF\xD8".b + "\xFF\xE0".b + [16].pack("n") + "JFIF\x00".b + "\x00".b * 9 +
         "\xFF\xC0".b + [17].pack("n") + "\x08".b + [120, 300].pack("nn") + "\x03".b + "\x00".b * 9

  def make_fixture(dir)
    Dir.mkdir(File.join(dir, "alpha"))
    Dir.mkdir(File.join(dir, "Beta"))
    Dir.mkdir(File.join(dir, ".hidden_dir"))
    File.write(File.join(dir, "notes.txt"), "first\n\n\tindented\nlast\n")
    File.write(File.join(dir, "big.log"), "x" * 5000)
    File.write(File.join(dir, ".dotfile"), "secret")
    File.binwrite(File.join(dir, "blob.bin"), "\x00\x01\x02" * 100)
    File.binwrite(File.join(dir, "pic.png"), PNG)
    File.binwrite(File.join(dir, "photo.jpg"), JPEG)
    File.symlink("notes.txt", File.join(dir, "link.txt"))
    File.symlink("/nonexistent/target", File.join(dir, "dangling"))
    File.symlink("alpha", File.join(dir, "alpha_link"))
    File.write(File.join(dir, "alpha", "inner.rb"), "puts 1\n")
    File.utime(Time.at(1_000_000), Time.at(1_000_000), File.join(dir, "big.log"))
    dir
  end

  def root? = Process.uid.zero?

  # Names that aren't valid UTF-8 or carry terminal escapes. Returns the dir.
  BAD_FILE = "caf\xE9.txt".dup.force_encoding(Encoding::UTF_8)
  BAD_DIR = "d\xFFir".dup.force_encoding(Encoding::UTF_8)
  ESC_FILE = "Zed\e]0;x\a.txt"

  def make_weird_names(dir)
    File.write(File.join(dir, BAD_FILE), "latin-1\n")
    File.write(File.join(dir, ESC_FILE), "escape\n")
    File.write(File.join(dir, "apple.txt"), "a\n")
    Dir.mkdir(File.join(dir, BAD_DIR))
    File.write(File.join(dir, BAD_DIR, "inside.txt"), "in\n")
    dir
  end

  # Undo chmod 000 (tests lock things) so the tmpdir can be removed. Top
  # down: a locked directory has to be opened up before it can be listed.
  def remove_fixture(dir)
    unlock = lambda do |path|
      File.chmod(0o755, path)
      Dir.each_child(path) do |name|
        child = File.join(path, name)
        next if File.symlink?(child)

        File.directory?(child) ? unlock.(child) : File.chmod(0o644, child)
      end
    end
    unlock.(dir)
    FileUtils.remove_entry(dir)
  end
end

class FileBrowserFormatTest < Minitest::Test
  F = FileBrowser::Format

  def test_size
    assert_equal "0 B", F.size(0)
    assert_equal "1023 B", F.size(1023)
    assert_equal "1.0 KiB", F.size(1024)
    assert_equal "1.5 MiB", F.size(1024 * 1024 * 3 / 2)
    assert_equal "120 GiB", F.size(120 * 1024**3)
    assert_equal "-", F.size(nil)
  end

  def test_mode
    assert_equal "-rw-r--r--", F.mode(0o644)
    assert_equal "drwxr-xr-x", F.mode(0o755, "directory")
    assert_equal "-rwsr-xr-x", F.mode(0o4755)
    assert_equal "-rwSr--r--", F.mode(0o4644)
    assert_equal "drwxrwxrwt", F.mode(0o1777, "directory")
    assert_equal "-rwxr-sr-x", F.mode(0o2755)
    assert_equal "lrwxrwxrwx", F.mode(0o777, "link")
  end

  def test_printable
    assert_equal "a    b", F.printable("a\tb")
    assert_equal "bell?", F.printable("bell\a")
    assert_equal "caf?", F.printable("caf\xE9".b)
    assert_equal "üñí", F.printable("üñí")
    assert_equal "c1??", F.printable("c1\u0085\u009b")
    assert_equal "a?b?c?d?", F.printable("a\u202eb\u202ac\u2066d\u2069")
    assert_equal "\u2029\u00a0", F.printable("\u2029\u00a0")
  end

  def test_error_drops_unbreakable_path
    Dir.children("/nonexistent-clayrb")
  rescue SystemCallError => e
    assert_equal "No such file or directory", F.error(e)
  end

  def test_category
    c = FileBrowser::Category
    assert_equal :image, c.of("a.PNG")
    assert_equal :text, c.of("Makefile")
    assert_equal :directory, c.of("x.png", directory: true)
    assert_equal :executable, c.of("ls", executable: true)
    assert_equal :file, c.of("data.bin")
    assert c.loadable_image?("a.png")
    refute c.loadable_image?("a.jpg"), "bundled raylib has no JPG decoder"
  end
end

class FileBrowserModelTest < Minitest::Test
  include FileBrowserFixture

  def setup
    @dir = make_fixture(Dir.mktmpdir("clayrb-fb"))
  end

  def teardown
    remove_fixture(@dir)
  end

  def names(listing) = listing.entries.map(&:name)

  def test_listing_sorts_dirs_first_case_insensitively_and_hides_dotfiles
    l = FileBrowser::Listing.new(@dir)
    assert_nil l.error
    assert_equal %w[alpha alpha_link Beta big.log blob.bin dangling link.txt notes.txt photo.jpg pic.png], names(l)
    assert_equal 3, l.directory_count
    l.show_hidden = true
    assert_equal %w[.hidden_dir alpha alpha_link Beta .dotfile], names(l).first(5)
    assert_equal 4, l.directory_count
    l.sort_by!(:size)
    assert_equal 4, l.directory_count
    l.show_hidden = false
    assert_equal 3, l.directory_count
  end

  def test_model_loads_without_warnings
    model = File.expand_path("../../examples/file_browser/model.rb", __dir__)
    _out, err, status = Open3.capture3(RbConfig.ruby, "-w", "-e", "require ARGV[0]", model)
    assert status.success?, err
    assert_empty err
  end

  def test_row_height_change_clamps_scroll
    50.times { |i| File.write(File.join(@dir, format("f%03d.txt", i)), "") }
    b = FileBrowser::Browser.new(@dir, row_height: 2, view_height: 20)
    b.end!
    assert_equal b.max_scroll, b.scroll_y
    b.row_height = 1
    assert_equal b.max_scroll, b.scroll_y
    assert_operator b.scroll_y, :<=, b.content_height - b.view_height
  end

  def test_sort_by_size_and_mtime_toggles_direction
    l = FileBrowser::Listing.new(@dir)
    l.sort_by!(:size)
    files = names(l).drop(3)
    assert_equal "big.log", files.last
    l.sort_by!(:size)
    assert l.reverse
    assert_equal "big.log", names(l)[3], "reversed: biggest file first, dirs still first"
    l.sort_by!(:mtime)
    refute l.reverse
    assert_equal "big.log", names(l)[3], "oldest first"
    assert_raises(ArgumentError) { l.sort_by!(:color) }
  end

  def test_entries_describe_links_and_errors
    l = FileBrowser::Listing.new(@dir)
    dangling = l[l.index_of("dangling")]
    assert dangling.symlink?
    assert dangling.broken_link?
    assert_equal "/nonexistent/target", dangling.link_target
    assert_match(/broken link/, dangling.error)

    link_dir = l[l.index_of("alpha_link")]
    assert link_dir.directory?
    assert link_dir.symlink?
    assert_equal "", link_dir.size_label

    link = l[l.index_of("link.txt")]
    assert_equal :text, link.category
    refute link.broken_link?
    assert_equal "#{File.size(File.join(@dir, "notes.txt"))} B", link.size_label
  end

  def test_unreadable_directory_reports_error
    skip "root can read anything" if root?
    locked = File.join(@dir, "locked")
    Dir.mkdir(locked)
    File.chmod(0o000, locked)
    l = FileBrowser::Listing.new(locked)
    assert_match(/Permission denied/, l.error)
    assert l.empty?
  end

  def test_missing_directory_reports_error
    l = FileBrowser::Listing.new(File.join(@dir, "nope"))
    assert_match(/No such file/, l.error)
  end

  def test_browser_navigation_remembers_selection
    b = FileBrowser::Browser.new(@dir)
    assert_equal "alpha", b.selected_entry.name
    b.select(b.listing.index_of("Beta"))
    b.navigate(File.join(@dir, "alpha"))
    assert_equal "inner.rb", b.selected_entry.name
    b.parent
    assert_equal @dir, b.path
    assert_equal "alpha", b.selected_entry.name, "parent selects the dir we came from"
    b.select(0)
    assert b.open_selected
    assert_equal File.join(@dir, "alpha"), b.path
    b.parent
    b.select(b.listing.index_of("notes.txt"))
    refute b.open_selected, "files don't open"
  end

  def test_browser_root_parent_is_noop
    b = FileBrowser::Browser.new("/")
    b.parent
    assert_equal "/", b.path
    assert_equal [["/", "/"]], b.breadcrumbs
  end

  def test_breadcrumbs
    b = FileBrowser::Browser.new(File.join(@dir, "alpha"))
    crumbs = b.breadcrumbs
    assert_equal ["/", "/"], crumbs.first
    assert_equal ["alpha", File.join(@dir, "alpha")], crumbs.last
    assert_equal crumbs.size - 1, File.join(@dir, "alpha").count("/")
    assert_same crumbs, b.breadcrumbs, "cached while the path stays"
    b.parent
    assert_equal [File.basename(@dir), @dir], b.breadcrumbs.last
    b.reload
    assert_equal [File.basename(@dir), @dir], b.breadcrumbs.last
  end

  def test_keyboard_movement_clamps_and_keeps_selection_visible
    50.times { |i| File.write(File.join(@dir, format("f%03d.txt", i)), "") }
    b = FileBrowser::Browser.new(@dir, row_height: 2, view_height: 20) # 10 rows visible
    assert_equal 10, b.visible_rows
    b.move(-5)
    assert_equal 0, b.selected
    b.move(12)
    assert_equal 12, b.selected
    assert_equal 6.0, b.scroll_y, "row 12 bottom (26) aligned to viewport bottom"
    b.page(1)
    assert_equal 21, b.selected
    b.end!
    assert_equal b.size - 1, b.selected
    assert_equal b.max_scroll, b.scroll_y
    assert_equal (b.size - 10)...b.size, b.visible_range
    b.home
    assert_equal 0.0, b.scroll_y
    b.scroll_by(-100)
    assert_equal 0.0, b.scroll_y
    b.scroll_by(5)
    assert_equal 2...13, b.visible_range, "partially visible rows at both edges included"
  end

  def test_typeahead_and_hidden_toggle_keep_selection
    b = FileBrowser::Browser.new(@dir)
    assert b.find_prefix("no")
    assert_equal "notes.txt", b.selected_entry.name
    refute b.find_prefix("zzz")
    b.toggle_hidden
    assert_equal "notes.txt", b.selected_entry.name
    b.sort_by!(:size)
    assert_equal "notes.txt", b.selected_entry.name
  end

  def test_names_that_are_not_valid_utf8_sort_and_match
    weird = make_weird_names(File.join(@dir, "weird").tap { |d| Dir.mkdir(d) })
    l = FileBrowser::Listing.new(weird)
    assert_nil l.error
    assert_equal [BAD_DIR, "apple.txt", BAD_FILE, ESC_FILE], names(l)
    assert_equal ["d?ir/", "caf?.txt", "Zed?]0;x?.txt"].sort,
                 [l[0].display_name + "/", l[2].display_name, l[3].display_name].sort
    assert_equal :text, l[2].category
    assert_equal 2, l.index_of(BAD_FILE)
    l.sort_by!(:size)
    assert_equal 4, l.size

    b = FileBrowser::Browser.new(weird)
    assert b.find_prefix("caf")
    assert_equal BAD_FILE, b.selected_entry.name
    assert b.find_prefix("ZED")
    assert_equal ESC_FILE, b.selected_entry.name
    assert b.find_prefix("d")
    assert_equal BAD_DIR, b.selected_entry.name
    b.open_selected
    assert_equal ["d?ir", File.join(weird, BAD_DIR)], b.breadcrumbs.last
    assert_equal ["inside.txt"], names(b.listing)
    b.parent
    assert_equal BAD_DIR, b.selected_entry.name

    missing = FileBrowser::Listing.new(File.join(weird, "gone\xE9".dup.force_encoding(Encoding::UTF_8)))
    assert_equal "No such file or directory", missing.error
  end

  def test_image_dimensions
    info = FileBrowser::ImageInfo
    { "a.png" => [PNG, [640, 480]], "a.gif" => [GIF, [32, 16]], "a.bmp" => [BMP, [100, 50]],
      "a.qoi" => [QOI, [7, 9]], "a.jpg" => [JPEG, [300, 120]] }.each do |name, (bytes, dims)|
      path = File.join(@dir, name)
      File.binwrite(path, bytes)
      assert_equal dims, info.dimensions(path), name
    end
    assert_nil info.dimensions(File.join(@dir, "notes.txt"))
    assert_nil info.dimensions(File.join(@dir, "missing.png"))
  end

  def preview(name) = FileBrowser::Preview.for(FileBrowser::Entry.new(@dir, name))

  def test_previews
    text = preview("notes.txt")
    assert text.text?
    assert_equal ["first", "", "    indented", "last"], text.lines
    assert_equal 4, text.line_count
    refute text.truncated

    assert_equal :none, preview("blob.bin").kind
    assert_equal :directory, preview("alpha").kind
    assert_match(/1 entry/, preview("alpha").message)
    assert_equal :error, preview("dangling").kind

    png = preview("pic.png")
    assert png.image?
    assert_equal [640, 480], png.dimensions
    assert_nil png.message
    jpg = preview("photo.jpg")
    assert_equal [300, 120], jpg.dimensions
    assert_match(/not supported/, jpg.message)
  end

  def test_line_count_with_and_without_trailing_newline
    sniff = FileBrowser::Preview::SNIFF_BYTES
    line = "#{'x' * 99}\n" # 100 bytes
    big = line * ((sniff / 100) + 10) # bigger than the sniff buffer: counted by streaming
    {
      "empty.txt" => ["", 0], "one.txt" => ["a", 1], "one_nl.txt" => ["a\n", 1], "two.txt" => ["a\nb", 2],
      "blank.txt" => ["\n\n", 2], "big.txt" => [big, big.count("\n")], "big_open.txt" => ["#{big}tail", big.count("\n") + 1]
    }.each do |name, (data, lines)|
      File.write(File.join(@dir, name), data)
      assert_equal lines, preview(name).line_count, name
    end
    assert preview("big.txt").truncated
  end

  def test_file_exactly_the_sniff_size_is_not_truncated
    sniff = FileBrowser::Preview::SNIFF_BYTES
    File.write(File.join(@dir, "exact.txt"), "#{'y' * 1023}\n" * (sniff / 1024))
    p = preview("exact.txt")
    assert_equal sniff, File.size(File.join(@dir, "exact.txt"))
    refute p.truncated
    assert_equal sniff / 1024, p.line_count
    File.write(File.join(@dir, "over.txt"), "#{'y' * sniff}z")
    assert preview("over.txt").truncated
  end

  def test_long_text_preview_is_truncated
    File.write(File.join(@dir, "long.txt"), (1..1000).map { |i| "line #{i}\n" }.join)
    p = preview("long.txt")
    assert_equal FileBrowser::Preview::MAX_LINES, p.lines.size
    assert p.truncated
    assert_equal 1000, p.line_count
  end

  def test_unreadable_file_preview_is_an_error
    skip "root can read anything" if root?
    path = File.join(@dir, "notes.txt")
    File.chmod(0o000, path)
    p = preview("notes.txt")
    assert_equal :error, p.kind
    assert_match(/Permission denied/, p.message)
  end

  def test_file_info_rows
    entry = FileBrowser::Entry.new(@dir, "notes.txt")
    rows = FileBrowser::FileInfo.rows(entry, FileBrowser::Preview.for(entry)).to_h
    assert_equal "notes.txt", rows["Name"]
    assert_equal File.join(@dir, "notes.txt"), rows["Path"]
    assert_equal "text", rows["Type"]
    size = File.size(File.join(@dir, "notes.txt"))
    assert_equal "#{size} B (#{size} bytes)", rows["Size"]
    assert_match(/\A-rw/, rows["Mode"])
    assert_match(/\(#{Process.uid}\) \/ .* \(#{Process.gid}\)/, rows["Owner"])
    assert_equal "4", rows["Lines"]

    dangling = FileBrowser::FileInfo.rows(FileBrowser::Entry.new(@dir, "dangling")).to_h
    assert_equal "broken symlink", dangling["Type"]
    assert_equal "/nonexistent/target (broken)", dangling["Link"]
    assert dangling["Error"]

    png = FileBrowser::Entry.new(@dir, "pic.png")
    assert_equal "640 x 480 px", FileBrowser::FileInfo.rows(png, FileBrowser::Preview.for(png)).to_h["Image"]
    assert_equal [], FileBrowser::FileInfo.rows(nil)
  end

  def test_truncator
    t = FileBrowser::Truncator.new(->(text, _cfg) { [text.length, 1] }, { text: {} })
    assert_equal "short", t.fit("short", 10, :text)
    assert_equal "abcdefghi…", t.fit("abcdefghijklmnop", 10, :text)
    assert_equal "abcde…mnop", t.fit("abcdefghijklmnop", 10, :text, mode: :middle)
    assert_equal "", t.fit("abc", 0, :text)
  end
end

class FileBrowserLayoutTest < Minitest::Test
  include FileBrowserFixture

  W = 110
  H = 30

  def setup
    @dir = make_fixture(Dir.mktmpdir("clayrb-fb"))
    @now = 100.0
    renderer = Clayrb::Terminal::Renderer.new(width: W, height: H)
    @renderer = renderer
    @ui = Clayrb::UI.new(width: W, height: H, measure_text: renderer)
    @app = FileBrowser::App.new(@dir, ui: @ui, metrics: FileBrowser::Theme::TERMINAL,
                                      media: FileBrowser::TerminalMedia.new, settle: 0, clock: -> { @now })
  end

  def teardown
    remove_fixture(@dir)
  end

  def frame = @app.layout

  def screen
    frame
    @renderer.to_plain(frame)
  end

  # Clicks the center of an element from the last frame.
  def click(id, at: @now)
    box = @ui.bounds(id) or flunk "no element #{id.inspect}"
    x = box[:x] + (box[:width] / 2)
    y = box[:y] + (box[:height] / 2)
    @now = at
    @ui.pointer(x, y, down: true)
    @app.pointer(x, y, pressed: true)
    @ui.pointer(x, y, down: false)
    @app.pointer(x, y, released: true)
    frame
  end

  def test_renders_listing_header_preview_info_and_status
    out = screen
    assert_includes out, "Name ^"
    assert_includes out, "Modified"
    %w[alpha Beta notes.txt pic.png dangling].each { |n| assert_includes out, n }
    refute_includes out, ".dotfile"
    assert_includes out, "DIR alpha"
    assert_includes out, "ERR dangling"
    assert_includes out, "Directory with 1 entry"
    assert_includes out, "10 items (3 dirs, 7 files)"
    assert_includes out, "1/10  alpha"
    assert_includes out, "Hidden: off"
  end

  def test_text_preview_and_info
    @app.select_name("notes.txt")
    out = screen
    assert_match(/1 first/, out)
    assert_match(/3     indented/, out)
    assert_match(/4 last/, out)
    assert_match(/Lines +4/, out)
    assert_match(/Mode +-rw/, out)
  end

  def test_image_placeholder_keeps_aspect_ratio
    @app.select_name("pic.png")
    out = screen
    assert_includes out, "pic.png 640x480"
    img = @ui.bounds(:image)
    # Terminal cells are ~2:1, so a 4:3 image is 8:3 in cells.
    assert_in_delta 640.0 / 480 * 2, img[:width] / img[:height], 0.35
  end

  def test_click_selects_and_double_click_opens
    frame
    row = @app.browser.listing.index_of("notes.txt")
    click([:row, row])
    assert_equal "notes.txt", @app.selected_entry.name
    click([:row, 0], at: 200.0)
    click([:row, 0], at: 200.1)
    assert_equal File.join(@dir, "alpha"), @app.browser.path
    assert_includes @renderer.to_plain(frame), "inner.rb"
  end

  def test_slow_second_click_does_not_open
    frame
    click([:row, 0], at: 10.0)
    click([:row, 0], at: 11.0)
    assert_equal @dir, @app.browser.path
  end

  def test_breadcrumbs_header_and_buttons
    @app.go(File.join(@dir, "alpha"))
    frame
    crumbs = @app.browser.breadcrumbs
    click([:crumb, crumbs.size - 2])
    assert_equal @dir, @app.browser.path
    click([:header, :size])
    assert_equal :size, @app.browser.listing.sort
    assert_includes screen, "Size ^"
    click(:hidden_button)
    assert @app.browser.show_hidden?
    assert_includes screen, ".dotfile"
    click(:up_button)
    assert_equal File.dirname(@dir), @app.browser.path
  end

  def test_keys
    frame
    @app.key(:end)
    assert_equal "pic.png", @app.selected_entry.name
    @app.key(:home)
    @app.key(:enter)
    assert_equal File.join(@dir, "alpha"), @app.browser.path
    @app.key(:backspace)
    assert_equal @dir, @app.browser.path
    @app.key(:toggle_hidden)
    assert @app.browser.show_hidden?
    @app.type_char("n")
    assert_equal "notes.txt", @app.selected_entry.name
    refute @app.key(:bogus)
  end

  def test_big_directory_is_virtualized_and_selection_scrolls_into_view
    1500.times { |i| File.write(File.join(@dir, format("file%04d.dat", i)), "") }
    @app.key(:reload)
    out = screen
    assert_includes out, "1510 items"
    small = frame.size
    @app.key(:end)
    out = screen
    assert_includes out, "file1499.dat", "selection kept in view"
    refute_includes out, "file0000.dat"
    assert_operator frame.size, :<=, small + 20, "render commands don't grow with the listing"

    @app.key(:home)
    frame
    box = @ui.bounds(:list_view)
    @ui.pointer(box[:x] + 5, box[:y] + 5)
    @app.wheel(-3)
    assert_equal 9.0, @app.browser.scroll_y, "3 notches down x 3 rows"
    out = screen
    refute_includes out, "DIR alpha"
    assert_includes out, @app.browser.entries[9].name
  end

  def test_scrollbar_drag
    300.times { |i| File.write(File.join(@dir, format("f%03d", i)), "") }
    @app.key(:reload)
    frame
    thumb = @ui.bounds(:thumb)
    x = thumb[:x] + 0.5
    y = thumb[:y] + 0.5
    @ui.pointer(x, y, down: true)
    @app.pointer(x, y, pressed: true)
    @ui.pointer(x, y + 5, down: true)
    @app.pointer(x, y + 5)
    @app.pointer(x, y + 5, released: true)
    assert_operator @app.browser.scroll_y, :>, 20
  end

  # Starts a thumb drag over 300 files; returns the press point.
  def start_thumb_drag
    300.times { |i| File.write(File.join(@dir, format("f%03d", i)), "") }
    @app.key(:reload)
    frame
    frame
    thumb = @ui.bounds(:thumb)
    x = thumb[:x] + 0.5
    y = thumb[:y] + 0.5
    @ui.pointer(x, y, down: true)
    @app.pointer(x, y, pressed: true)
    [x, y]
  end

  def drag_after_change(x, y)
    frame
    @ui.pointer(x, y + 3, down: true)
    @app.pointer(x, y + 3)
    @app.pointer(x, y + 6)
    @ui.pointer(x, y + 6, down: false)
    @app.pointer(x, y + 6, released: true)
    b = @app.browser
    assert_operator b.scroll_y, :>=, 0
    assert_operator b.scroll_y, :<=, b.max_scroll
  end

  def test_scrollbar_drag_survives_reload_that_shrinks_list
    x, y = start_thumb_drag
    300.times { |i| File.delete(File.join(@dir, format("f%03d", i))) }
    @app.key(:reload)
    drag_after_change(x, y)
    assert_nil @app.thumb
    assert_in_delta 0, @app.browser.scroll_y
  end

  def test_scrollbar_drag_ends_when_navigating_away
    x, y = start_thumb_drag
    @app.go(File.join(@dir, "alpha"))
    drag_after_change(x, y)
    assert_in_delta 0, @app.browser.scroll_y
    @app.go(:parent) # back to the long listing: the old drag must not resume
    frame
    @app.pointer(x, y + 10)
    assert_in_delta 0, @app.browser.scroll_y
  end

  def test_names_that_are_not_valid_utf8_render_scrubbed
    weird = make_weird_names(File.join(@dir, "weird").tap { |d| Dir.mkdir(d) })
    @app.go(weird)
    out = screen
    assert_includes out, "caf?.txt"
    assert_includes out, "Zed?]0;x?.txt"
    assert_includes out, "d?ir"
    refute_includes out, "\e"
    @app.type_char("z")
    ansi = @renderer.to_ansi(frame)
    refute_includes ansi, "\e]"
    refute_includes ansi, "\a"
    assert_includes @renderer.to_plain(frame), "Zed?]0;x?.txt"
    @app.select_name(BAD_DIR)
    @app.open_selected
    assert_includes screen, "inside.txt"
  end

  def test_unreadable_directory_shows_error_and_can_go_back
    skip "root can read anything" if root?
    locked = File.join(@dir, "locked")
    Dir.mkdir(locked)
    File.chmod(0o000, locked)
    @app.go(locked)
    assert_includes screen, "Cannot read directory: Permission denied"
    @app.key(:parent)
    assert_equal "locked", @app.selected_entry.name
  end

  # Regression: clay v0.14 had room for only 10 clip/scroll elements and only
  # freed stale ones on scroll input (now patched / automatic in clayrb-core).
  # Many frames of switching previews must not error.
  def test_switching_previews_for_many_frames_stays_within_clay_limits
    40.times do |i|
      @app.key(i.even? ? :end : :home)
      @app.select_name("notes.txt") if i % 3 == 0
      frame
    end
    assert_empty @ui.context.errors
  end

  def test_text_preview_scroll_resets_when_the_file_changes
    # Two long files: switching to a short one would let clay clamp the
    # position back to 0 by itself.
    %w[long.txt long2.txt].each { |n| File.write(File.join(@dir, n), (1..200).map { |i| "line #{i}" }.join("\n")) }
    @app.go(:reload)
    @app.select_name("long.txt")
    frame
    frame
    assert @ui.scroll_to(:text_view, y: -30)
    frame
    assert_equal(-30.0, @ui.scroll_position(:text_view)[:y])
    @app.select_name("long2.txt")
    frame
    assert_equal 0.0, @ui.scroll_position(:text_view)[:y]
  end

  def test_terminal_input_parsing
    frame
    main = FileBrowser::TerminalMain
    assert main.handle_input(@app, "\e[B\e[B")
    assert_equal 2, @app.browser.selected
    main.handle_input(@app, "\e[F")
    assert_equal "pic.png", @app.selected_entry.name
    main.handle_input(@app, "\e[H\r")
    assert_equal File.join(@dir, "alpha"), @app.browser.path
    main.handle_input(@app, "\x7f")
    assert_equal @dir, @app.browser.path
    main.handle_input(@app, "\e[H\r\x08") # many terminals send ^H for Backspace
    assert_equal @dir, @app.browser.path
    refute @app.browser.show_hidden?
    main.handle_input(@app, ".")
    assert @app.browser.show_hidden?
    frame
    box = @ui.bounds([:row, 4])
    # SGR mouse press + release on row 4 (1-based cell coordinates)
    main.handle_input(@app, "\e[<0;#{box[:x].to_i + 3};#{box[:y].to_i + 1}M\e[<0;#{box[:x].to_i + 3};#{box[:y].to_i + 1}m")
    assert_equal 4, @app.browser.selected
    refute main.handle_input(@app, "q")
  end

  # Records what input handling does to the app.
  class InputRecorder
    attr_reader :calls

    def initialize = @calls = []
    def ui = self
    def method_missing(name, *args, **kw) = @calls << [name, args, kw]
    def respond_to_missing?(*) = true
  end

  def test_terminal_input_split_across_reads
    main = FileBrowser::TerminalMain
    input = "\e[<65;10;5M\e[<64;10;5M\e[Bx\e[1;3A\e[99zé".b
    whole = InputRecorder.new
    assert main.handle_input(whole, input)
    # The two wheel notches cancel out: no clay scroll.
    assert_equal %i[pointer wheel pointer wheel key type_char key type_char], whole.calls.map(&:first)
    # Clay scroll input is batched per call, so it's compared as a total.
    without_scroll = ->(calls) { calls.reject { _1[0] == :scroll } }
    scrolled = ->(calls) { calls.select { _1[0] == :scroll }.sum { _1[1][1] } }
    (1...input.bytesize).each do |i|
      app = InputRecorder.new
      parser = main::InputParser.new
      assert main.handle_input(app, input.byteslice(0, i), parser), "quit when split at #{i}"
      assert main.handle_input(app, input.byteslice(i..), parser), "quit when split at #{i}"
      refute parser.pending?
      assert_equal whole.calls, without_scroll.(app.calls), "split at #{i}"
      assert_in_delta 0, scrolled.(app.calls), 1e-9, "split at #{i}"
    end
    # Byte by byte, too.
    app = InputRecorder.new
    parser = main::InputParser.new
    input.each_char.flat_map(&:bytes).each { |b| assert main.handle_input(app, b.chr, parser) }
    assert_equal whole.calls, without_scroll.(app.calls)
    assert_in_delta 0, scrolled.(app.calls), 1e-9
  end

  def test_terminal_dot_continues_typeahead
    main = FileBrowser::TerminalMain
    frame
    main.handle_input(@app, "notes.")
    refute @app.browser.show_hidden?, "a dot inside a typed name is typeahead"
    assert_equal "notes.txt", @app.selected_entry.name
    @now += 2 # typeahead expired
    main.handle_input(@app, ".")
    assert @app.browser.show_hidden?
    assert_equal "notes.txt", @app.selected_entry.name
  end

  def wheel_at(box, button, times = 1)
    seq = "\e[<#{button};#{box[:x].to_i + 3};#{box[:y].to_i + 3}M" * times
    FileBrowser::TerminalMain.handle_input(@app, seq)
    frame
  end

  def test_terminal_wheel_scrolls_text_preview_and_list
    File.write(File.join(@dir, "long.txt"), (1..200).map { |i| "line #{i}\n" }.join)
    80.times { |i| File.write(File.join(@dir, format("f%03d", i)), "") }
    @app.go(:reload)
    @app.select_name("long.txt")
    frame
    frame
    view = @ui.bounds(:text_view)
    list_scroll = @app.browser.scroll_y
    wheel_at(view, 65) # down
    assert_in_delta(-3, @ui.scroll_position(:text_view)[:y], 0.01)
    assert_in_delta list_scroll, @app.browser.scroll_y, 0.01, "the list stays put"
    wheel_at(view, 65, 3) # one read with several notches: all count
    assert_in_delta(-12, @ui.scroll_position(:text_view)[:y], 0.01)
    wheel_at(view, 64)
    assert_in_delta(-9, @ui.scroll_position(:text_view)[:y], 0.01)

    list = @ui.bounds(:list_view)
    before = @app.browser.scroll_y
    wheel_at(list, 65)
    assert_in_delta before + 3, @app.browser.scroll_y, 0.01
    assert_in_delta(-9, @ui.scroll_position(:text_view)[:y], 0.01, "the preview stays put")
  end

  def test_terminal_eof_quits
    r, w = IO.pipe
    w.write("\e[B")
    w.close
    parser = FileBrowser::TerminalMain::InputParser.new
    main = FileBrowser::TerminalMain
    assert_equal [[:key, :down]], Timeout.timeout(2) { main.read_input(parser, r) }
    events = Timeout.timeout(2) { main.read_input(parser, r) } # used to spin forever
    assert_equal [[:quit]], events
    refute main.apply(@app, events)
  ensure
    r&.close
  end

  def test_status_bar_and_info_follow_changes
    @app.select_name("notes.txt")
    out = screen
    assert_includes out, "10 items (3 dirs, 7 files)"
    rows = @app.info_rows
    assert_same rows, @app.info_rows, "cached while the selection stays"
    assert_equal "4", rows.to_h["Lines"]

    @app.key(:toggle_hidden)
    assert_includes screen, "12 items (4 dirs, 8 files)"
    assert_equal "notes.txt", @app.info_rows.to_h["Name"]

    Dir.mkdir(File.join(@dir, "gamma"))
    File.write(File.join(@dir, "notes.txt"), "one\ntwo\n")
    @app.go(:reload)
    out = screen
    assert_includes out, "13 items (5 dirs, 8 files)"
    assert_equal "2", @app.info_rows.to_h["Lines"]
    assert_match(/Lines +2/, out)

    @app.select_name("pic.png")
    assert_equal "640 x 480 px", @app.info_rows.to_h["Image"]
    @app.go(File.join(@dir, "alpha"))
    out = screen
    assert_includes out, "1 items (0 dirs, 1 files)"
    assert_equal "inner.rb", @app.info_rows.to_h["Name"]
    assert_equal ["alpha", File.join(@dir, "alpha")], @app.browser.breadcrumbs.last
  end

  def test_terminal_quit_keys
    main = FileBrowser::TerminalMain
    refute main.handle_input(InputRecorder.new, "q")
    refute main.handle_input(InputRecorder.new, "\e") # nothing follows: a lone Esc
    refute main.handle_input(InputRecorder.new, "\e[B\e")
    parser = main::InputParser.new
    assert_empty parser.feed("\e[<64;10;5M\e").map(&:first) - [:mouse]
    assert parser.pending?
    assert_equal [[:quit]], parser.flush # no more bytes arrived in time
    refute parser.pending?
    # A sequence cut off for good is dropped rather than typed.
    assert_empty parser.feed("\e[<64;1")
    assert_empty parser.flush
  end

  def test_example_script_runs
    out, err, status = Open3.capture3({ "COLUMNS" => "100", "LINES" => "25" }, RbConfig.ruby,
                                      File.expand_path("../../examples/file_browser.rb", __dir__),
                                      "--terminal", "--plain", "--select", "notes.txt", @dir)
    assert status.success?, err
    assert_includes out, "notes.txt"
    assert_includes out, "indented"
  end

  def test_example_script_accepts_non_utf8_dir_and_select
    weird = make_weird_names(File.join(@dir, "weird").tap { |d| Dir.mkdir(d) })
    out, err, status = Open3.capture3({ "COLUMNS" => "100", "LINES" => "25" }, RbConfig.ruby,
                                      File.expand_path("../../examples/file_browser.rb", __dir__),
                                      "--terminal", "--plain", "--select", BAD_FILE, File.join(weird, BAD_DIR, ".."))
    assert status.success?, err
    assert_includes out, "Name      caf?.txt"
  end

  def test_raylib_window_smoke
    skip "set CLAYRB_GUI_TESTS=1 to open a raylib window" unless ENV["CLAYRB_GUI_TESTS"]

    Dir.mktmpdir do |tmp|
      shot = File.join(tmp, "fb.png")
      File.binwrite(File.join(@dir, "real.png"), File.binread(Dir.glob("/usr/share/pixmaps/*.png").first)) rescue nil # rubocop:disable Style/RescueModifier
      _out, err, status = Open3.capture3(RbConfig.ruby, File.expand_path("../../examples/file_browser.rb", __dir__),
                                         "--frames", "15", "--select", "real.png", "--screenshot", shot, @dir)
      assert status.success?, err
      assert File.size?(shot), "screenshot written"
    end
  end
end
