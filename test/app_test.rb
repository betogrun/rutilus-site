# frozen_string_literal: true

require "json"
require "minitest/autorun"
require_relative "../app"

class AppTest < Minitest::Test
  def test_home_renders_landing_page_with_live_versions_and_security_headers
    res = Rutilus::TestRunner.new(APP).get("/")

    assert_equal 200, res[:status]
    assert_equal "text/html; charset=utf-8", res[:headers]["content-type"]
    assert_equal "nosniff", res[:headers]["x-content-type-options"]
    assert_equal "DENY", res[:headers]["x-frame-options"]
    assert_includes res[:headers]["content-security-policy"], "default-src 'none'"
    assert_includes res[:body], "Rutilus"
    assert_includes res[:body], "v#{Rutilus::VERSION}"
    assert_includes res[:body], "Ruby #{RUBY_VERSION}"
    assert_includes res[:body], "Served live by Rutilus"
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

  def test_unknown_route_returns_404_with_security_headers
    res = Rutilus::TestRunner.new(APP).get("/does-not-exist")

    assert_equal 404, res[:status]
    assert_equal "Not Found", res[:body]
    assert_equal "nosniff", res[:headers]["x-content-type-options"]
  end
end
