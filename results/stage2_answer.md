## 結論

- **2026 年 11 月の売上（税抜き）は 11,473,040 円です**（対象は 1,637 件の注文）。
- **目標の 12,000,000 円には届いていません。** 目標比は約 95.6%（526,960 円不足）です。社内ルールでは **Yellow** にあたります。
- **ルールで決まっている次の対応**：営業企画部が、翌月（12 月）の第 1 営業日までに、12 月の売上の見通しを経理部に共有します。
  - 12 月の第 1 営業日は 2026-12-01（火）です。今日は 12-08 なので、期限はもう過ぎています。共有が済んでいるかを確認してください。
  - 報告する前に、数字は経理部の承認を受けます。承認前の数字は社外に出してはいけません。
  - Red（95% 未満）ではないので、Red のときの対応（5 営業日以内に原因分析のレビューを開き、経営会議に報告する）は対象になりません。

## 根拠

**売上の定義**（Glue の用語集「Shop Glossary」の「売上（Net Sales）」）
- 税抜きの `amount - tax_amount` を合計します。
- `status = 'completed'` の注文だけを数え、`is_test = true` のテスト注文は外します。
- `ordered_at` は UTC で保存されているので、9 時間足して JST の月で区切ります。

**社内ルール**（`monthly-sales-reporting-policy.md`「月次売上の報告ルール POL-SALES-01」、オーナーは経理部）
- 2026 年 11 月の目標は 12,000,000 円です。
- 判定は、目標比 100% 以上が Green、95% 以上 100% 未満が Yellow、95% 未満が Red です。
- 今回の 95.6% は Yellow の範囲です。95% のラインは 11,400,000 円で、売上はこれを 73,040 円上回っています。

## 実行した SQL

```sql
SELECT sum("amount" - "tax_amount") AS "net_sales_jpy",
       count(*) AS "orders"
FROM "arn:aws:glue:us-east-1:111122223333:table/shop/orders"
WHERE "status" = 'completed'
  AND NOT "is_test"
  AND "ordered_at" + interval '9' hour >= timestamp '2026-11-01 00:00:00'
  AND "ordered_at" + interval '9' hour <  timestamp '2026-12-01 00:00:00'
```

結果は `net_sales_jpy = 11,473,040`、`orders = 1,637` でした。
