#!/usr/bin/env bash
# Glue Data Catalog の Business Context：用語集「Shop Glossary」を作り、テーブルと列に用語を付ける（段 1）
# 前提：Glue の自動検出がオン（40-context.sh で OPTED_IN にしている）で、テーブルがアセットとして登録済み
# 注意：zsh では GID が予約変数なので、用語集の ID は GLID に入れる
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh
export AWS_PAGER=""
GLID=$(aws glue create-glossary --name "Shop Glossary" --description "架空の EC ショップの業務用語" --query Id --output text)
echo "$GLID" > .glossary_id

# テーブルに「売上（Net Sales）」
T=$(jq -c '.table[0]' business-terms.json)
TID=$(aws glue create-glossary-term --glossary-identifier "$GLID" --name "$(jq -r .name <<<"$T")" \
  --short-description "$(jq -r .short <<<"$T")" --long-description "$(jq -r .long <<<"$T")" --query Id --output text)
aws glue associate-glossary-terms --asset-identifier "$TABLE_ARN" --glossary-term-identifiers "$TID" >/dev/null

# 列ごとの用語（列は iterable form "columns" の項目として指定する）
for col in $(jq -r '.columns | keys[]' business-terms.json); do
  C=$(jq -c --arg c "$col" '.columns[$c]' business-terms.json)
  CID=$(aws glue create-glossary-term --glossary-identifier "$GLID" --name "$(jq -r .name <<<"$C")" \
    --short-description "$(jq -r .short <<<"$C")" --query Id --output text)
  aws glue associate-glossary-terms --asset-identifier "$TABLE_ARN" --iterable-form-name columns \
    --item-identifier "$col" --glossary-term-identifiers "$CID" >/dev/null
done
aws glue get-asset --identifier "$TABLE_ARN" --query GlossaryTerms
aws glue list-iterable-forms --asset-identifier "$TABLE_ARN" --iterable-form-name columns --query 'Items[].GlossaryTerms' --output json
