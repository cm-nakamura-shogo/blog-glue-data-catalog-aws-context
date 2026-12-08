#!/usr/bin/env bash
# S3 にデータを置き、Glue のテーブルと Athena のワークグループを作る。用語集はStep 1で追加する
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh

aws s3 mb "s3://${BUCKET}" >/dev/null 2>&1 || true
aws s3 cp data/orders.csv "s3://${BUCKET}/data/orders/orders.csv"

aws athena create-work-group --name "$WG" \
  --configuration "ResultConfiguration={OutputLocation=s3://${BUCKET}/athena-results/},EnforceWorkGroupConfiguration=true" \
  >/dev/null 2>&1 || true

run() {  # Athena で DDL を流して終わるまで待つ
  local id; id=$(aws athena start-query-execution --work-group "$WG" --query-string "$1" --query QueryExecutionId --output text)
  while :; do
    s=$(aws athena get-query-execution --query-execution-id "$id" --query QueryExecution.Status.State --output text)
    [[ $s == SUCCEEDED ]] && break
    [[ $s == FAILED || $s == CANCELLED ]] && { aws athena get-query-execution --query-execution-id "$id" --query QueryExecution.Status; exit 1; }
    sleep 1
  done
}
run "CREATE DATABASE IF NOT EXISTS ${DB}"
run "CREATE EXTERNAL TABLE IF NOT EXISTS ${DB}.${TABLE} (
  order_id string, ordered_at timestamp, customer_id string, status string,
  amount int, tax_amount int, is_test boolean)
COMMENT '架空の EC ショップの注文。1 行が 1 注文。'
ROW FORMAT DELIMITED FIELDS TERMINATED BY ','
LOCATION 's3://${BUCKET}/data/orders/'
TBLPROPERTIES ('skip.header.line.count'='1')"
echo "done: ${DB}.${TABLE}（workgroup ${WG}）"
