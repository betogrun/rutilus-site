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

    assert_includes res[:body], "Ruby logic."
    assert_includes res[:body], "Native edge I/O."
    assert_includes res[:body], "v#{Rutilus::VERSION}"
    assert_includes res[:body], "RUBY #{RUBY_VERSION}"
    assert_includes res[:body], "SERVED LIVE BY RUTILUS #{Rutilus::VERSION}"
    assert_includes res[:body], 'href="/favicon.svg"'
    assert_includes res[:body], 'src="/app.js"'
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
    sandbox.module_eval(snippets.fetch("routing"))
    sandbox.module_eval(snippets.fetch("effects"))
    example_app = sandbox.const_get(:APP)

    # Verify the Minitest snippet runs directly against the Routing snippet.
    test_body = snippets.fetch("testing").sub("assert_equal 200, res[:status]", "res")
    post_res = sandbox.module_eval(test_body)
    assert_equal 200, post_res[:status]
    assert_equal({ "slug" => "hello", "title" => "Edge Ruby" }, JSON.parse(post_res[:body]))

    # Verify the Effects snippet runs cleanly against the pinned gem.
    effects_runner = Rutilus::TestRunner.new(
      example_app,
      handlers: {
        kv_get: ->(_) { "alberto" },
        fetch: ->(_) { { status: 200, body: "ok" } }
      }
    )
    dash_res = effects_runner.get("/dashboard")
    assert_equal 200, dash_res[:status]
    assert_equal({ "profile" => "alberto", "stats" => { "status" => 200, "body" => "ok" } }, JSON.parse(dash_res[:body]))

    # Verify the Safe ERB snippet renders cleanly with its documented locals.
    erb_template = snippets.fetch("erb").split("# Rendered").first
    rendered = Rutilus::Template.render(
      erb_template,
      locals: { user_name: "<script>x</script>", svg_mark: "<svg>ok</svg>" }
    )
    assert_includes rendered, "&lt;script&gt;x&lt;/script&gt;"
    assert_includes rendered, "<svg>ok</svg>"
  end
end
