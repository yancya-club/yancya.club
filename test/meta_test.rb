# frozen_string_literal: true

require "minitest/autorun"

# 全ページ共通のメタ情報（lang / viewport / favicon / OGP）の検証 (#11)
class MetaTest < Minitest::Test
  REPO_ROOT = File.expand_path("..", __dir__)
  DOCS = File.join(REPO_ROOT, "docs")
  SITE_URL = "https://yancya.club"

  ALL_PAGES = Dir.glob("**/*.html", base: DOCS).sort.freeze
  SEASON_PAGES = ALL_PAGES.grep(%r{\Ayancya-club-\d+-\d+/index\.html\z}).freeze
  # シーズンページはルート直下の /favicon.ico の自動取得に任せ、<link rel="icon"> を書かない
  ICON_LINKED_PAGES = (ALL_PAGES - SEASON_PAGES).freeze

  VIEWPORT = /<meta name="viewport" content="width=device-width, ?initial-scale=1">/
  ICON_LINK = %(<link rel="icon" href="/favicon.ico">)

  def read(page)
    File.read(File.join(DOCS, page))
  end

  # head 相当の範囲だけを取り出す。<head> や <body> のタグを省略しているページもあるため、
  # </head>・<body>・<main> のうち最初に現れるものを head の終わりとみなす
  def head_of(page)
    html = read(page)
    head_end = html.index(%r{</head>|<body[\s>]|<main[\s>]})

    assert head_end, "#{page}: head の終わりが見つからない"
    html[0...head_end]
  end

  def og(page, property)
    head_of(page)[/<meta property="og:#{property}" content="([^"]*)"/, 1]
  end

  def test_page_inventory_is_not_empty
    assert_operator SEASON_PAGES.size, :>=, 19
    assert_includes ICON_LINKED_PAGES, "index.html"
    assert_includes ICON_LINKED_PAGES, "events/index.html"
    assert_includes ICON_LINKED_PAGES, "events/_template/index.html"
  end

  def test_every_page_declares_japanese_lang_on_html_element
    ALL_PAGES.each do |page|
      html = read(page)

      assert_equal 1, html.scan(/<html[\s>]/).size, "#{page}: <html> 開始タグが1つではない"
      assert_includes html, %(<html lang="ja">), "#{page}: <html lang=\"ja\"> が無い"
      assert_equal 1, html.scan("</html>").size, "#{page}: </html> が1つではない"
    end
  end

  def test_every_page_has_exactly_one_viewport_meta_in_head
    ALL_PAGES.each do |page|
      assert_equal 1, read(page).scan('name="viewport"').size, "#{page}: viewport が1つではない"
      assert_match VIEWPORT, head_of(page), "#{page}: viewport が head に無い"
    end
  end

  def test_favicon_is_served_from_site_root
    root = File.join(DOCS, "favicon.ico")

    assert File.exist?(root), "docs/favicon.ico が無い（/favicon.ico の自動取得に掛からない）"
    assert_equal File.binread(File.join(DOCS, "images", "favicon.ico")), File.binread(root),
                 "docs/favicon.ico が docs/images/favicon.ico と一致しない"
  end

  def test_non_season_pages_link_favicon_explicitly
    ICON_LINKED_PAGES.each do |page|
      assert_equal 1, read(page).scan('rel="icon"').size, "#{page}: rel=\"icon\" が1つではない"
      assert_includes head_of(page), ICON_LINK, "#{page}: #{ICON_LINK} が head に無い"
    end
  end

  def test_top_page_has_ogp
    assert_equal "website", og("index.html", "type")
    assert_equal "やんちゃクラブ公式ホームページ", og("index.html", "title")
    assert_equal "#{SITE_URL}/", og("index.html", "url")
    assert_equal "#{SITE_URL}/images/yancya-club.png", og("index.html", "image")
    refute_empty og("index.html", "description").to_s, "og:description が空"
  end

  def test_top_page_description_matches_og_description
    description = head_of("index.html")[/<meta name="description" content="([^"]*)"/, 1]

    assert_equal og("index.html", "description"), description
  end

  # og:image は絶対 URL なので、指す先のファイルが docs/ に実在することを確かめる
  def test_og_images_exist_in_docs
    (ALL_PAGES - ["events/_template/index.html"]).each do |page|
      url = og(page, "image") or next

      assert url.start_with?("#{SITE_URL}/"), "#{page}: og:image が自サイトの絶対 URL ではない: #{url}"
      path = File.join(DOCS, url.delete_prefix("#{SITE_URL}/"))

      assert File.exist?(path), "#{page}: og:image の実体が無い: #{url}"
    end
  end
end
