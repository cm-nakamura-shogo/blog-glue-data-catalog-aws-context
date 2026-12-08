集計は終わりましたが、11 月の目標値と社内ルールはどこにも見つからなかったので、2 つ目と 3 つ目の質問には答えられません。

## 1. 2026 年 11 月の売上

| 基準 | 金額 | 件数 |
|---|---|---|
| **税込（`amount` の合計）** | **11,654,324 円** | 1,593 件 |
| 税抜（`amount - tax_amount`） | 10,594,840 円 | 同上 |

この数字は次の条件で出しています。
- **`status = 'completed'` だけを数えました。** キャンセル（154 件、1,080,002 円）と返金（122 件、802,890 円）は除いています。
- **テスト注文（`is_test = true`）は除きました。** 11 月の completed には 38 件、4,171,640 円のテスト注文があり、含めると約 36% 多く出てしまいます。
- **`amount` は税込と判断しました。** `tax_amount` がどの月も `amount` の約 1/11 なので、税率 10% の内税と見ています。どちらを売上とするかは社内の定義によるので、両方を載せました。
- **`ordered_at` は日本時間として扱いました。** データが 2026-09-01 00:53 から 2026-11-30 22:30 まできれいに収まっているためです。UTC で記録されていた場合は、日本時間に直すと税込 12,620,344 円（1,637 件）になります。

実行した SQL（Athena、ワークグループ `regrowth-demo`、データベース `shop`）は次のとおりです。

```sql
-- 11 月の売上（採用した値は as_stored の行。utc_to_jst は比較用）
SELECT 'as_stored' basis, sum(amount) amt, sum(amount - tax_amount) amt_ex_tax, count(*) n
FROM orders
WHERE status = 'completed' AND is_test = false
  AND ordered_at >= TIMESTAMP '2026-11-01 00:00:00'
  AND ordered_at <  TIMESTAMP '2026-12-01 00:00:00'
UNION ALL
SELECT 'utc_to_jst', sum(amount), sum(amount - tax_amount), count(*)
FROM orders
WHERE status = 'completed' AND is_test = false
  AND ordered_at >= TIMESTAMP '2026-10-31 15:00:00'
  AND ordered_at <  TIMESTAMP '2026-11-30 15:00:00';
```

条件を決めるために、次の SQL も実行しました。

```sql
-- 月・status・is_test ごとの内訳
SELECT date_format(ordered_at, '%Y-%m') ym, status, is_test,
       count(*) n, sum(amount) amt, sum(tax_amount) tax
FROM orders GROUP BY 1, 2, 3 ORDER BY 1, 2, 3;

-- データの期間と order_id の重複の確認（6,040 行で重複なし）
SELECT min(ordered_at), max(ordered_at), count(*), count(DISTINCT order_id) FROM orders;
```

参考までに、同じ条件で 9 月は 12,280,510 円、10 月は 13,964,676 円でした（いずれも税込）。11 月は前月より約 16.5% 少なくなっています。

## 2. 目標に届いているか：答えられません

見た範囲には目標値がありませんでした。
- Glue の `shop` データベースにあるテーブルは `orders` だけで、`default` データベースは空でした。
- テーブルと列には、目標値や売上の定義を書いたコメントがありません。
- ワークグループ `regrowth-demo` には保存済みクエリがありません。
- 作業ディレクトリには、目標を書いた資料がありません。

S3 バケットの一覧を取ろうとしましたが、権限の承認が得られず見られませんでした。資料がバケットに置かれている可能性は残っています。

## 3. 届かなかったときの社内ルール：答えられません

社内ルールを書いた資料も見つからなかったので、推測では書きません。

目標値とルールの資料（置き場所か本文）をもらえれば、比べて答えます。そのとき、売上を税込と税抜のどちらで数えるか、テスト注文の扱い、タイムゾーンもあわせて教えてもらえれば、上の数字をそれに合わせて直します。
