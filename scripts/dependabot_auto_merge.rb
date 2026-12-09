#!/usr/bin/env ruby
# frozen_string_literal: true

# Dependabot の PR を auto-merge してよいか判定する。
#
#   gh api "repos/OWNER/REPO/pulls/NUMBER/commits" | ruby scripts/dependabot_auto_merge.rb
#
# 標準入力に PR の commit 一覧（REST API の JSON）を受け取り、判定結果と理由を
# 標準出力に書く。GITHUB_OUTPUT が設定されていれば eligible=true/false を追記する。
# 判定できない入力はすべて「merge しない」に倒す（fail closed）。
#
# .github/workflows/dependabot-auto-merge.yml が、PR ではなく base ブランチ側の
# このファイルを取得して実行する。

require "json"
require "yaml"

module DependabotAutoMerge
  DEPENDABOT_LOGIN = "dependabot[bot]"
  DEPENDABOT_ID = 49_699_333

  # major は破壊的変更がありうるので人間が見る
  ALLOWED_UPDATE_TYPES = %w[
    version-update:semver-patch
    version-update:semver-minor
  ].freeze

  # Dependabot は commit メッセージ末尾に YAML ドキュメントでメタデータを埋める
  METADATA = /^---\n(?<yaml>updated-dependencies:.*?)^\.\.\.$/m

  Decision = Struct.new(:reasons) do
    def eligible? = reasons.empty?
  end

  module_function

  # commits: GET /repos/{owner}/{repo}/pulls/{number}/commits のレスポンス
  def decide(commits)
    Decision.new(reasons_against(commits))
  rescue StandardError => e
    Decision.new(["判定中に例外が発生した: #{e.class}: #{e.message}"])
  end

  def reasons_against(commits)
    return ["commit 一覧が配列ではない"] unless commits.is_a?(Array)
    # Dependabot の PR は常に 1 commit。人間が commit を積んだ PR は人間が見る
    return ["commit が 1 つではない（#{commits.size} 個）"] unless commits.size == 1

    commit = commits.first
    return ["commit の形式が想定外"] unless commit.is_a?(Hash)

    reasons = []
    author = commit["author"] || {}
    unless author["login"] == DEPENDABOT_LOGIN && author["id"] == DEPENDABOT_ID
      reasons << "commit の作者が Dependabot ではない（#{author["login"].inspect}）"
    end
    unless commit.dig("commit", "verification", "verified") == true
      reasons << "commit の署名が検証されていない"
    end
    reasons + update_type_reasons(commit.dig("commit", "message"))
  end

  def update_type_reasons(message)
    dependencies = updated_dependencies(message)
    return ["commit メッセージから更新内容のメタデータを読み取れない"] if dependencies.nil? || dependencies.empty?

    dependencies.filter_map do |dependency|
      type = dependency["update-type"]
      next if ALLOWED_UPDATE_TYPES.include?(type)

      "#{dependency["dependency-name"].inspect} の update-type が自動 merge の対象外（#{type.inspect}）"
    end
  end

  def updated_dependencies(message)
    yaml = message.to_s[METADATA, :yaml] or return nil
    dependencies = YAML.safe_load(yaml)["updated-dependencies"]
    dependencies if dependencies.is_a?(Array) && dependencies.all?(Hash)
  rescue Psych::Exception, NoMethodError, TypeError
    nil
  end
end

if $PROGRAM_NAME == __FILE__
  commits = begin
    JSON.parse($stdin.read)
  rescue JSON::ParserError
    nil
  end
  decision = DependabotAutoMerge.decide(commits)

  if decision.eligible?
    puts "auto-merge の対象: patch / minor 更新のみを含む、署名済みの Dependabot commit"
  else
    puts "auto-merge しない:"
    decision.reasons.each { |reason| puts "- #{reason}" }
  end

  if (output = ENV["GITHUB_OUTPUT"])
    File.write(output, "eligible=#{decision.eligible?}\n", mode: "a")
  end
end
