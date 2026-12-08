# Glue Data Catalog と AWS Context で月次売上を調べる

re:Growth 2026 東京のデモコードです。架空の注文データ6,040件に同じ質問をして、テーブルの説明、用語集、月次報告ルールのどこまで参照できるかで回答を比較します。

| Step | 参照する情報 | 今回の結果 |
| --- | --- | --- |
| 0 | 注文データとテーブル定義 | 税込11,654,324円と税抜10,594,840円を併記。注文日時を日本時間とみなした |
| 1 | テーブルと列に関連付けた用語 | 税抜11,473,040円。目標額は分からない |
| 2 | 用語集と社内文書をAWS Context経由で参照 | 目標比95.6%でYellow。翌月第1営業日までに見通しを共有する |

## 実行手順

AWS CLI 2.43.3で検証しました。Bash、jq、Python 3を使用します。MCPで質問するときはClaude Codeとuvxも使います。スクリプトは検証専用のAWS環境で実行してください。Glueデータベース `shop`、Athenaワークグループ `regrowth-demo`、固定名のIAMロールを作成します。後片付けではこれらとデモ用S3バケットの内容を削除します。

リポジトリのルートで、検証用のAWSプロファイルを指定します。

```bash
export AWS_PROFILE=your-demo-profile AWS_REGION=us-east-1 AWS_PAGER=""
source ./env.sh
python3 gen_data.py
./00-setup.sh
```

1. [Step 0の質問](results/stage0_prompt.txt)を使い、注文データとGlueテーブル定義から売上を求めます。
2. Glueの自動検出を有効にし、テーブルがアセットとして登録されたら、用語を関連付けます。

   ```bash
   aws glue put-catalog-discovery --mode OPTED_IN
   aws glue get-asset --identifier "$TABLE_ARN" --query Id
   ./50-business-metadata.sh
   ```

3. [Step 1の質問](results/stage1_prompt.txt)で、用語の定義に従って集計します。
4. [社内文書](docs/monthly-sales-reporting-policy.md)をナレッジベースに取り込み、GlueとナレッジベースをAgent Contextに接続します。

   ```bash
   ./30-knowledge-base.sh
   ./40-context.sh
   ./20-context-mcp.sh "$(cat .agent_context)"
   ```

5. 取り込みが完了したら、新しいClaude Codeセッションで[Step 2の質問](results/stage2_prompt.txt)の `<agent-context-id>` を作成したIDに置き換えて実行します。各Stepの回答例は [results](results/) にあります。AWSの識別子は例示用です。

## 後片付け

検証が終わったら、作成時と同じプロファイルとリージョンで `./99-cleanup.sh` を実行します。Glueの自動検出の設定はアカウントに残ります。MCPの登録は `claude mcp remove agent-context --scope project` で解除できます。
