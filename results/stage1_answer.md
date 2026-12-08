## 結論

- **2026 年 11 月の売上は 11,473,040 円（税抜き、1,637 件）です。**
- **目標に届いたかどうかは判断できません。** Business Context にも Glue Data Catalog にも、11 月の売上目標の金額が登録されていませんでした。
- **目標に届かなかったときの社内ルールも、カタログの中には見つかりませんでした。** そのため「次に何をするか」は答えられません。

## 売上の定義（用語集「売上（Net Sales）」、オーナーは経理部）

orders テーブルに付いていた用語の定義どおりに数えました。

1. 税込みの `amount` から `tax_amount` を引いた、税抜きの額を足す
2. `status = 'completed'` だけを数え、cancelled と refunded は入れない
3. 社内のテスト注文（`is_test = true`）は外す
4. `ordered_at` は UTC で保存されているので、9 時間足した JST で月を区切る

## 実行した SQL（ワークグループ regrowth-demo）

```sql
SELECT SUM(amount - tax_amount) AS net_sales_jpy, COUNT(*) AS orders
FROM shop.orders
WHERE status = 'completed'
  AND is_test = false
  AND ordered_at + INTERVAL '9' HOUR >= TIMESTAMP '2026-11-01 00:00:00'
  AND ordered_at + INTERVAL '9' HOUR <  TIMESTAMP '2026-12-01 00:00:00'
```
結果は 11,473,040 円、1,637 件です。

確認のために、11 月（JST）の注文を status と is_test で分けて数えました。`is_test` が NULL の行はありませんでした。

```sql
SELECT status, is_test, COUNT(*) AS n, SUM(amount - tax_amount) AS net
FROM shop.orders
WHERE ordered_at + INTERVAL '9' HOUR >= TIMESTAMP '2026-11-01 00:00:00'
  AND ordered_at + INTERVAL '9' HOUR <  TIMESTAMP '2026-12-01 00:00:00'
GROUP BY 1, 2 ORDER BY 1, 2
```

| status | is_test | 件数 | 税抜き額 |
|---|---|---|---|
| completed | false | 1,637 | **11,473,040**（売上） |
| completed | true | 38 | 3,792,400 |
| cancelled | false / true | 155 / 3 | 987,800 / 299,400 |
| refunded | false / true | 122 / 5 | 713,080 / 499,000 |

## 目標とルールを探した範囲

- 用語集は「Shop Glossary」の 1 つだけでした。用語は 6 つ（売上、注文日時、注文金額、消費税額、注文の状態、テスト注文）で、どれにも目標の金額や、届かなかったときの対応は書かれていませんでした。
- `search-assets` で「売上」「目標」「target」「ルール」を検索しました。見つかったのは orders テーブルだけでした。
- shop データベースの中のテーブルは orders だけでした。データベースのアセットにも用語は付いていません。

目標が判断できないのは、データが足りないからではなく、目標とルールがまだ登録されていないからです。11 月の目標金額と未達時のルールを用語集（売上の用語の LongDescription など）に登録すれば、届いたかどうかと次の対応を判断できます。
