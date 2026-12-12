# yancya.club
yancya.club のコンテンツ

## デプロイと公開確認

GitHub Pages の Settings → Pages → Build and deployment は「Deploy from a branch」で、公開元は `main` の `/docs`。PR が main にマージされると GitHub Pages が自動でビルドする。

1. 作業ブランチで変更し、リポジトリ直下でテストとローカルリンク検査を実行する。Ruby、minitest、jq、lychee を使う。

   ```sh
   ruby -e 'Dir["test/*_test.rb"].sort.each { |file| require_relative file }'
   lychee --offline --root-dir ./docs --exclude-path 'docs/events/_template' 'docs/**/*.html'
   ```

2. PR を作成し、外部リンクも検査する `link-checker` の成功と公開の承認を確認してからマージする。
3. GitHub CLI で公開元、main の先頭 SHA、最新ビルドを確認する。

   ```sh
   gh api repos/yancya-club/yancya.club/pages --jq '{build_type,source,html_url}'
   gh api repos/yancya-club/yancya.club/commits/main --jq .sha
   gh api repos/yancya-club/yancya.club/pages/builds/latest --jq '{status,commit,error}'
   ```

4. `status` が `built` で `commit` が公開対象の SHA と一致したら、[本番サイト](https://yancya.club/) の変更箇所を確認する。イベント一覧なら `curl -fsSL https://yancya.club/events/` で掲載順とリンク先を確認できる。

ビルドが失敗した場合は Actions の「pages build and deployment」でログを確認する。公開済みの変更を戻す場合は、対象 PR の Revert から取り消し用 PR を作り、同じ手順で公開する。

## 新シーズン追加手順

やんちゃクラブは100回ごとにシーズンページ（サムネイル100枚 + index.html）を追加する。
例として 1701-1800 シーズンを追加する場合:

1. **画像を配置する**

   `docs/yancya-club-1701-1800/` を作り、サムネイル画像を
   `yancya-club-1701-1800.001.jpeg` 〜 `yancya-club-1701-1800.100.jpeg` の命名で置く
   （連番3桁ゼロ埋め。枚数は100固定でなくてもよい）。

2. **生成スクリプトを実行する**（開始日・終了日は配信日）

   ```sh
   ruby scripts/new_season.rb docs/yancya-club-1701-1800 2026/05/13 2026/08/20
   ```

   ディレクトリ内の jpeg を昇順に列挙した `index.html` が生成され、
   トップページに追記すべき1行が標準出力に表示される。
   書き込む前に内容を確認したいときは `--dry-run` を付ける。

3. **トップページにリンクを追記する**

   `docs/index.html` の「Past seasons」セクション末尾に、手順2で表示された
   `<p><a href="yancya-club-1701-1800">やんちゃクラブ１７０１〜１８００</a> (2026/05/13〜2026/08/20)</p>`
   形式の行を追記する。

4. 「デプロイと公開確認」に従い、トップページのリンクとシーズンページの画像を確認する。

### テスト

```sh
ruby test/new_season_test.rb
```

生成 HTML が既存の `docs/yancya-club-1601-1700/index.html` と完全一致することを含めて検証する。

## イベント追加手順

1. **テンプレートをコピーする**

   `docs/events/_template/index.html` を `docs/events/<slug>/index.html`
   （年次イベントは `docs/events/<slug>/<year>/index.html`）にコピーし、
   タイトル・OGP・募集要項（場所・日時・料金・予約要否など）を埋める。
   画像は同ディレクトリに `image.webp` として配置する。

2. **一覧ページに追記する**

   `docs/events/index.html` の「やんちゃクラブイベント予定」セクションに
   イベントへのリンクを追記する。リンクには開催日を `data-date="YYYY-MM-DD"` 形式で付ける（「現在告知中のイベントはありません。」の
   プレースホルダ文はイベントが1件以上あれば削除する）。

3. **開催後、実施済みへ移動する**

   イベント終了後、「やんちゃクラブイベント予定」から「実施済みイベント」
   セクションへ開催日付きのリンクを移動する。予定が空になったらプレースホルダを戻す。「実施済みイベント」は開催日降順を維持する。

4. 追加・移動のたびに「デプロイと公開確認」に従って公開する。

### テスト

```sh
ruby test/events_test.rb
```

「イベント予定」見出し直下のプレースホルダ表示、実施済みイベントの開催日降順、
テンプレートに必要なセクションが揃っていることを検証する。

## Dependabot の PR

GitHub Actions の更新は Dependabot が週次で PR を出し、条件を満たすものだけ自動で merge される
（`.github/workflows/dependabot-auto-merge.yml`）。

| 守り | 中身 |
|------|------|
| commit SHA 固定 | リンク検査の `uses:` はタグではなく commit SHA で指定する。タグの付け替えで中身がすり替わらない |
| cooldown | リリースから7日経っていない版は PR にしない（`.github/dependabot.yml`） |
| 更新内容の判定 | 署名が検証された Dependabot の commit 1つだけで、全依存が patch / minor 更新のときだけ対象にする（`scripts/dependabot_auto_merge.rb`） |
| 必須チェック | ruleset `require-link-check` が `link-checker` の成功を merge の条件にする。自動マージを有効にする前に必須チェック名を照合する |

major 更新と、条件から外れた PR は自動では merge されない。内容を確認して手で merge する。

リポジトリ設定側の前提は次の2つ。どちらかが欠けると auto-merge は有効にならない。

- Settings → General → **Allow auto-merge** が有効
- main に `link-checker` を必須とする ruleset がある

### テスト

```sh
ruby test/dependabot_auto_merge_test.rb
ruby test/required_checks_test.rb
```

patch / minor だけが対象になること、署名なし・作者違い・commit 追加・メタデータ欠落が
すべて「merge しない」に倒れることを検証する。
