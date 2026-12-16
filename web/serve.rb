# frozen_string_literal: true

# Serves web/dist for development: http://localhost:8000
#
#   bundle exec rake web:serve      # PORT=8000
#
# Any static file server works; this one just makes sure .wasm is served as
# application/wasm (WebAssembly.compileStreaming insists) and nothing is cached.
require "webrick"

root = File.expand_path(ARGV[0] || "dist", __dir__)
port = Integer(ENV.fetch("PORT", "8000"))
mime = WEBrick::HTTPUtils::DefaultMimeTypes.merge("wasm" => "application/wasm", "mjs" => "text/javascript",
                                                  "js" => "text/javascript", "rb" => "text/plain")
server = WEBrick::HTTPServer.new(Port: port, BindAddress: "127.0.0.1", DocumentRoot: root, MimeTypes: mime,
                                 AccessLog: [])
server.config[:RequestCallback] = ->(_req, res) { res["Cache-Control"] = "no-store" }
trap("INT") { server.shutdown }
puts "serving #{root} at http://localhost:#{port}/"
server.start
