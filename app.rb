# frozen_string_literal: true

require "rutilus"

views_dir = __dir__ ? File.expand_path("views", __dir__) : nil
APP = Rutilus::App.new(views: views_dir && Dir.exist?(views_dir) ? views_dir : nil)

# Apply standard security headers with a strict CSP allowing our inline stylesheet.
APP.use(
  &Rutilus::Middleware.secure_headers(
    csp: "default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"
  )
)

APP.get "/" do |c|
  c.erb(:index, locals: {
    version: Rutilus::VERSION,
    ruby_version: RUBY_VERSION
  })
end

APP.get "/status" do |c|
  c.json({
    framework: "Rutilus",
    version: Rutilus::VERSION,
    ruby_version: RUBY_VERSION,
    platform: RUBY_PLATFORM,
    architecture: "sans-io-fiber-effects",
    runtime: "cloudflare-workers"
  })
end

APP.not_found do |c|
  c.text("Not Found", status: 404)
end

APP.itself
