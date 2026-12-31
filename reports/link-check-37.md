# やんちゃフェス Vol.001 のリンク再確認（2026-12-31 19:13 JST）

[#37](https://github.com/yancya-club/yancya.club/issues/37) のエラー2件を [イベントページ](../docs/events/fes/001/index.html)（2ca1577）と照合した。どちらも掲載先の内容を確認できたため、URL と CI 設定を維持する。

| 掲載先 | [検出時](https://github.com/yancya-club/yancya.club/actions/runs/43802011638) | curl GET（2回） | lychee 0.25.0（除外なし） |
| --- | --- | --- | --- |
| [Google マップの徒歩ルート](https://www.google.com/maps/dir/?api=1&origin=35.6538781%2C139.6938606&destination=35.6571678%2C139.697934&travelmode=walking) | 403 | 200 / 200 | 403 |
| [渋谷La.mama 公式アクセス](https://www.lamama.net/access/) | 500 | 200 / 200 | 200 |

- Google マップの応答にはページタイトルと出発地・目的地の両座標が含まれていた。経路の画面表示は未確認。クライアントによって応答が異なり、403 だけではリンク切れと判断できない。[#41](https://github.com/yancya-club/yancya.club/pull/41) で [CI](../.github/workflows/link-checker.yml) はこの経路だけを除外済み。
- La.mama の ACCESS ページには「渋谷区道玄坂1-15-3 プリメーラ道玄坂B1」とある。500 は再現せず、一時障害とみて引き続き CI で検査する。

## 再確認方法

HTML の `&amp;` を復元した上記 URL をそれぞれ次のコマンドに渡す。curl では両方とも転送はなかった。lychee は標準入力で URL 自体を検査する。

```sh
curl -sSL -w '\n%{response_code} %{num_redirects} %{url_effective}\n' "$url"
printf '%s\n' "$url" | lychee --no-progress -vv -
```
