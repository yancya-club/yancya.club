# frozen_string_literal: true

require "minitest/autorun"

# 共通 CSS（docs/css/common.css）の参照の検証 (#10)
class CommonCssTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  DOCS = File.join(REPO_ROOT, "docs")
  COMMON_CSS = File.join(DOCS, "css", "common.css")

  # 共通 CSS を使うページと、そのページから見た common.css への相対パス
  COMMON_CSS_PAGES = {
    "index.html" => "css/common.css",
    "events/index.html" => "../css/common.css"
  }.freeze

  ALL_PAGES = Dir.glob("**/*.html", base: DOCS).sort.freeze

  def read(page)
    File.read(File.join(DOCS, page))
  end

  def stylesheet_hrefs(page)
    read(page).scan(/<link rel="stylesheet" href="([^"]*)"/).flatten
  end

  def test_common_css_exists_and_is_not_empty
    assert File.exist?(COMMON_CSS), "docs/css/common.css が無い"
    refute_empty File.read(COMMON_CSS).strip, "docs/css/common.css が空"
  end

  def test_common_css_pages_link_it_with_the_right_relative_path
    COMMON_CSS_PAGES.each do |page, href|
      assert_equal [href], stylesheet_hrefs(page).grep(/common\.css/), "#{page}: common.css の参照が #{href} ではない"

      resolved = File.expand_path(href, File.dirname(File.join(DOCS, page)))

      assert_equal COMMON_CSS, resolved, "#{page}: #{href} が docs/css/common.css を指していない"
    end
  end

  # 抽出元のインライン <style> が残っていると、common.css とスタイルが二重管理に戻る
  def test_common_css_pages_have_no_inline_style_block
    COMMON_CSS_PAGES.each_key do |page|
      refute_match(/<style[\s>]/, read(page), "#{page}: インライン <style> が残っている")
    end
  end

  # イベント個別ページとシーズンページは対象外（当てると見た目が変わる）
  def test_other_pages_do_not_link_common_css
    (ALL_PAGES - COMMON_CSS_PAGES.keys).each do |page|
      assert_empty stylesheet_hrefs(page).grep(/common\.css/), "#{page}: 対象外のページが common.css を参照している"
    end
  end
end
