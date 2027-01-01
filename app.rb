# frozen_string_literal: true

require "rutilus"

views_dir = __dir__ ? File.expand_path("views", __dir__) : nil
APP = Rutilus::App.new(views: views_dir && Dir.exist?(views_dir) ? views_dir : nil)

APP.use(&Rutilus::Middleware.secure_headers)

APP.get "/" do |c|
  c.erb(:index, locals: {
    app_name: "rutilus-site",
    version: Rutilus::VERSION,
    ruby_version: RUBY_VERSION
  })
end

APP.get "/status" do |c|
  c.json({
    app: "rutilus-site",
    framework: "Rutilus",
    version: Rutilus::VERSION,
    ruby_version: RUBY_VERSION,
    platform: RUBY_PLATFORM
  })
end

APP
