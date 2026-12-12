# frozen_string_literal: true

require "minitest/autorun"
require "json"
require "open3"

class RequiredChecksTest < Minitest::Test
  def eligible?(*contexts)
    checks = contexts.map { |name| { context: name } }
    rules = [{ type: "required_status_checks", parameters: { required_status_checks: checks } }]
    filter = File.expand_path("../scripts/require_link_checker.jq", __dir__)
    _, error, status = Open3.capture3("jq", "-e", "-f", filter, stdin_data: JSON.generate(rules))
    assert_empty error
    status.success?
  end

  def test_requires_link_checker_by_name
    refute eligible?
    refute eligible?("other")
    assert eligible?("other", "link-checker")
  end
end
