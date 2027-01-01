# frozen_string_literal: true

require "cgi"
require "json"
require "minitest/autorun"
require_relative "../app"

class AppTest < Minitest::Test
  def test_home_renders_swiss_grid_landing_page_with_live_versions_and_strict_csp
    res = Rutilus::TestRunner.new(APP).get("/")

    assert_equal 200, res[:status]
    assert_equal "text/html; charset=utf-8", res[:headers]["content-type"]
    assert_equal "nosniff", res[:headers]["x-content-type-options"]
    assert_equal "DENY", res[:headers]["x-frame-options"]

    csp = res[:headers]["content-security-policy"]
    assert_includes csp, "default-src 'none'"
    assert_includes csp, "script-src 'self'"
    refute_includes csp, "script-src 'unsafe-inline'"

    assert_includes res[:body], "Ruby apps"
    assert_includes res[:body], "on the edge."
    assert_includes res[:body], "v#{Rutilus::VERSION}"
    assert_includes res[:body], "RUBY #{RUBY_VERSION}"
    assert_includes res[:body], "SERVED LIVE BY RUTILUS #{Rutilus::VERSION}"
    assert_includes res[:body], 'href="/favicon.svg"'
    assert_includes res[:body], 'src="/app.js"'
    assert_includes res[:body], '<script src="/theme.js"></script>'
    assert_includes res[:body], "Cloudflare Workers Free Tier"
    assert_includes res[:body], "bundle install"
    assert_includes res[:body], 'role="tabpanel"'
    assert_includes res[:body], 'rel="canonical"'
    assert_includes res[:body], 'aria-current="page"'
  end

  def test_theme_js_serves_pre_paint_theme_boot_script
    res = Rutilus::TestRunner.new(APP).get("/theme.js")

    assert_equal 200, res[:status]
    assert_equal "application/javascript; charset=utf-8", res[:headers]["content-type"]
    assert_equal "public, max-age=3600", res[:headers]["cache-control"]
    assert_includes res[:body], "rutilus-theme"
    assert_includes res[:body], "prefers-color-scheme: light"
    refute_includes res[:body], "localStorage.setItem"
    refute_includes res[:body], 'classList.add("js")'
  end

  def test_status_returns_live_runtime_metadata_json
    res = Rutilus::TestRunner.new(APP).get("/status")

    assert_equal 200, res[:status]
    assert_equal "application/json; charset=utf-8", res[:headers]["content-type"]

    body = JSON.parse(res[:body])
    assert_equal "Rutilus", body["framework"]
    assert_equal Rutilus::VERSION, body["version"]
    assert_equal RUBY_VERSION, body["ruby_version"]
    assert_equal "sans-io-fiber-effects", body["architecture"]
    assert_equal "cloudflare-workers", body["runtime"]
  end

  def test_favicon_serves_ruby_flame_svg_with_cache_header
    res = Rutilus::TestRunner.new(APP).get("/favicon.svg")

    assert_equal 200, res[:status]
    assert_equal "image/svg+xml; charset=utf-8", res[:headers]["content-type"]
    assert_includes res[:headers]["cache-control"], "public"
    assert_includes res[:body], "<svg"
    assert_includes res[:body], "rutilus-flame"
  end

  def test_app_js_serves_progressive_enhancement_script
    res = Rutilus::TestRunner.new(APP).get("/app.js")

    assert_equal 200, res[:status]
    assert_equal "application/javascript; charset=utf-8", res[:headers]["content-type"]
    assert_includes res[:headers]["cache-control"], "public"
    assert_includes res[:body], "rutilus-theme"
    assert_includes res[:body], "data-code-tab"
    assert_includes res[:body], 'classList.add("js")'
  end

  def test_unknown_route_returns_404_with_security_headers
    res = Rutilus::TestRunner.new(APP).get("/does-not-exist")

    assert_equal 404, res[:status]
    assert_equal "Not Found", res[:body]
    assert_equal "nosniff", res[:headers]["x-content-type-options"]
  end

  def test_displayed_code_examples_execute_cleanly_against_rutilus
    html = Rutilus::TestRunner.new(APP).get("/")[:body]
    snippets = html.scan(/<pre class="code-surface" data-code-panel="(\w+)"[^>]*>(.*?)<\/pre>/m).to_h do |name, body|
      [name, CGI.unescapeHTML(body.gsub(/<[^>]+>/, ""))]
    end

    sandbox = Module.new
    sandbox.module_eval(snippets.fetch("app"))
    sandbox.module_eval(snippets.fetch("middleware"))
    sandbox.module_eval(snippets.fetch("parallel"))
    sandbox.module_eval(snippets.fetch("storage"))
    example_app = sandbox.const_get(:APP)

    runner = Rutilus::TestRunner.new(
      example_app,
      handlers: {
        kv_get: ->(_) { "alberto" },
        fetch: ->(_) { { status: 200, body: "ok" } },
        d1_first: ->(_) { { "slug" => "hello", "title" => "Edge Ruby" } }
      }
    )

    # Verify the App snippet routes and Middleware response header.
    root_res = runner.get("/")
    assert_equal 200, root_res[:status]
    assert_equal "Hello from Ruby on the edge!", root_res[:body]
    assert_equal "Rutilus", root_res[:headers]["x-powered-by"]

    hello_res = runner.get("/hello/ruby")
    assert_equal 200, hello_res[:status]
    assert_equal({ "message" => "Hello, ruby!", "ruby" => RUBY_VERSION }, JSON.parse(hello_res[:body]))

    # Verify the mounted sub-app from the Middleware snippet.
    health_res = runner.get("/api/health")
    assert_equal 200, health_res[:status]
    assert_equal({ "ok" => true }, JSON.parse(health_res[:body]))
    assert_equal "Rutilus", health_res[:headers]["x-powered-by"]

    # Verify the Parallel I/O snippet.
    dash_res = runner.get("/dashboard")
    assert_equal 200, dash_res[:status]
    assert_equal({ "profile" => "alberto", "stats" => { "status" => 200, "body" => "ok" } }, JSON.parse(dash_res[:body]))

    # Verify the Storage snippet (D1 query + zero-copy R2 stream + path traversal block).
    post_res = runner.get("/posts/hello")
    assert_equal 200, post_res[:status]
    assert_equal({ "slug" => "hello", "title" => "Edge Ruby" }, JSON.parse(post_res[:body]))

    file_res = runner.get("/files/logo.svg")
    assert_equal "r2_stream", file_res[:type]
    assert_equal "FILES", file_res[:binding]
    assert_equal "public/logo.svg", file_res[:key]

    bad_file_res = runner.get("/files/..%2Fsecret")
    assert_equal 404, bad_file_res[:status]
  end
end
