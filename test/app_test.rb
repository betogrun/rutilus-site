# frozen_string_literal: true

require "json"
require "minitest/autorun"
require_relative "../app"

class AppTest < Minitest::Test
  def test_home_renders_erb_with_security_headers
    res = Rutilus::TestRunner.new(APP).get("/")

    assert_equal 200, res[:status]
    assert_equal "text/html; charset=utf-8", res[:headers]["content-type"]
    assert_equal "nosniff", res[:headers]["x-content-type-options"]
    assert_includes res[:body], "rutilus-site"
  end

  def test_status_returns_json
    res = Rutilus::TestRunner.new(APP).get("/status")

    assert_equal 200, res[:status]
    body = JSON.parse(res[:body])
    assert_equal "Rutilus", body["framework"]
    assert_equal Rutilus::VERSION, body["version"]
  end
end
