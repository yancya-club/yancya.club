# frozen_string_literal: true

require "minitest/autorun"
require "json"
require "open3"
require "rbconfig"
require "tempfile"
require_relative "../scripts/dependabot_auto_merge"

class DependabotAutoMergeTest < Minitest::Test
  SCRIPT = File.expand_path("../scripts/dependabot_auto_merge.rb", __dir__)

  # Dependabot が実際に作る commit メッセージの形（2026-12 時点の実物から採取）
  def message(*update_types)
    deps = update_types.map do |type|
      lines = [
        "- dependency-name: actions/checkout",
        "  dependency-version: 7.0.2",
        "  dependency-type: direct:production",
      ]
      lines << "  update-type: #{type}" if type
      lines.join("\n")
    end

    <<~MESSAGE.chomp
      chore(deps): bump actions/checkout from 7.0.1 to 7.0.2

      Bumps [actions/checkout](https://github.com/actions/checkout) from 7.0.1 to 7.0.2.
      - [Release notes](https://github.com/actions/checkout/releases)
      - [Commits](https://github.com/actions/checkout/compare/v7.0.1...v7.0.2)

      ---
      updated-dependencies:
      #{deps.join("\n")}
      ...

      Signed-off-by: dependabot[bot] <support@github.com>
    MESSAGE
  end

  # GET /repos/{owner}/{repo}/pulls/{number}/commits の1要素
  def commit(message: self.message("version-update:semver-patch"),
             login: "dependabot[bot]", id: 49_699_333, verified: true)
    {
      "sha" => "0" * 40,
      "author" => login && { "login" => login, "id" => id },
      "commit" => {
        "message" => message,
        "verification" => { "verified" => verified, "reason" => verified ? "valid" : "unsigned" },
      },
    }
  end

  def decide(*commits)
    DependabotAutoMerge.decide(commits)
  end

  def test_patch_update_is_eligible
    decision = decide(commit(message: message("version-update:semver-patch")))

    assert decision.eligible?
    assert_empty decision.reasons
  end

  def test_minor_update_is_eligible
    assert decide(commit(message: message("version-update:semver-minor"))).eligible?
  end

  def test_major_update_is_not_eligible
    decision = decide(commit(message: message("version-update:semver-major")))

    refute decision.eligible?
    assert_match(/semver-major/, decision.reasons.join("\n"))
  end

  def test_grouped_update_requires_every_dependency_to_be_allowed
    assert decide(commit(message: message("version-update:semver-patch", "version-update:semver-minor"))).eligible?
    refute decide(commit(message: message("version-update:semver-patch", "version-update:semver-major"))).eligible?
  end

  def test_missing_update_type_is_not_eligible
    refute decide(commit(message: message(nil))).eligible?
  end

  def test_message_without_metadata_is_not_eligible
    refute decide(commit(message: "bump something")).eligible?
  end

  def test_empty_dependency_list_is_not_eligible
    refute decide(commit(message: "bump\n\n---\nupdated-dependencies: []\n...\n")).eligible?
  end

  def test_broken_metadata_is_not_eligible
    refute decide(commit(message: "bump\n\n---\nupdated-dependencies: [\n...\n")).eligible?
    refute decide(commit(message: "bump\n\n---\n- just\n- a list\n...\n")).eligible?
    refute decide(commit(message: "bump\n\n---\nupdated-dependencies:\n- not a mapping\n...\n")).eligible?
  end

  def test_unverified_commit_is_not_eligible
    decision = decide(commit(verified: false))

    refute decision.eligible?
    assert_match(/署名/, decision.reasons.join("\n"))
  end

  def test_commit_by_someone_else_is_not_eligible
    refute decide(commit(login: "yancya", id: 1_514_370)).eligible?
    refute decide(commit(login: "dependabot[bot]", id: 1)).eligible?
    refute decide(commit(login: nil)).eligible?
  end

  # 人間が Dependabot のブランチに commit を積んだ PR は対象外にする
  def test_only_single_commit_pull_request_is_eligible
    refute decide.eligible?
    refute decide(commit, commit).eligible?
  end

  def test_unexpected_shapes_are_not_eligible
    refute DependabotAutoMerge.decide(nil).eligible?
    refute DependabotAutoMerge.decide({ "message" => "Not Found" }).eligible?
    refute DependabotAutoMerge.decide([{}]).eligible?
  end

  def run_cli(stdin)
    Tempfile.create("github_output") do |output|
      stdout, status = Open3.capture2(
        { "GITHUB_OUTPUT" => output.path }, RbConfig.ruby, SCRIPT, stdin_data: stdin
      )
      [stdout, status, File.read(output.path)]
    end
  end

  def test_cli_writes_eligible_true_to_github_output
    stdout, status, output = run_cli(JSON.generate([commit]))

    assert status.success?
    assert_equal "eligible=true\n", output
    assert_match(/auto-merge/, stdout)
  end

  def test_cli_writes_eligible_false_and_prints_reasons
    stdout, status, output = run_cli(JSON.generate([commit(message: message("version-update:semver-major"))]))

    assert status.success?
    assert_equal "eligible=false\n", output
    assert_match(/semver-major/, stdout)
  end

  def test_cli_treats_unparsable_input_as_not_eligible
    _stdout, status, output = run_cli("<html>502 Bad Gateway</html>")

    assert status.success?
    assert_equal "eligible=false\n", output
  end
end
