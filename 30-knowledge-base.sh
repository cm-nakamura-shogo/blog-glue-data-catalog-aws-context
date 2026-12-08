#!/usr/bin/env bash
# ポリシー文書（docs/）を、Bedrock のマネージドなナレッジベースに入れる。ベクトルストアの用意は要らない
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh
ROLE=regrowth-demo-kb-role
aws s3 cp docs/ "s3://${BUCKET}/docs/" --recursive --only-show-errors

aws iam create-role --role-name "$ROLE" --assume-role-policy-document "{
  \"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"Service\":\"bedrock.amazonaws.com\"},
  \"Action\":\"sts:AssumeRole\",\"Condition\":{\"StringEquals\":{\"aws:SourceAccount\":\"${ACCOUNT_ID}\"}}}]}" >/dev/null 2>&1 || true
aws iam put-role-policy --role-name "$ROLE" --policy-name s3-read --policy-document "{
  \"Version\":\"2012-10-17\",\"Statement\":[
   {\"Effect\":\"Allow\",\"Action\":\"s3:ListBucket\",\"Resource\":\"arn:aws:s3:::${BUCKET}\"},
   {\"Effect\":\"Allow\",\"Action\":\"s3:GetObject\",\"Resource\":\"arn:aws:s3:::${BUCKET}/docs/*\"}]}"
ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/${ROLE}"
sleep 10  # ロールが使えるようになるのを待つ

if [[ -f .kb_id ]]; then KB_ID=$(cat .kb_id); else
KB_ID=$(aws bedrock-agent create-knowledge-base --name regrowth-demo-policies \
  --description "架空の EC ショップの社内ルール（re:Growth デモ用）" --role-arn "$ROLE_ARN" \
  --knowledge-base-configuration '{"type":"MANAGED","managedKnowledgeBaseConfiguration":{"embeddingModelType":"MANAGED"}}' \
  --query knowledgeBase.knowledgeBaseId --output text)
echo "$KB_ID" > .kb_id
fi
until [[ $(aws bedrock-agent get-knowledge-base --knowledge-base-id "$KB_ID" --query knowledgeBase.status --output text) == ACTIVE ]]; do sleep 5; done

# マネージド型のナレッジベースは、S3 を「コネクタ」としてつなぐ（S3 のデータソース型は使えない）
DS_ID=$(aws bedrock-agent create-data-source --knowledge-base-id "$KB_ID" --name "${DS_NAME:-docs}" \
  --data-source-configuration "{\"type\":\"MANAGED_KNOWLEDGE_BASE_CONNECTOR\",\"managedKnowledgeBaseConnectorConfiguration\":{\"connectorParameters\":{
    \"type\":\"S3\",\"version\":\"1\",\"connectionConfiguration\":{\"bucketName\":\"${BUCKET}\",\"bucketOwnerAccountId\":\"${ACCOUNT_ID}\"},
    \"filterConfiguration\":{\"inclusionPrefixes\":[\"docs/\"]}}}}" \
  --query dataSource.dataSourceId --output text)
until [[ $(aws bedrock-agent get-data-source --knowledge-base-id "$KB_ID" --data-source-id "$DS_ID" --query dataSource.status --output text) == AVAILABLE ]]; do sleep 5; done
JOB=$(aws bedrock-agent start-ingestion-job --knowledge-base-id "$KB_ID" --data-source-id "$DS_ID" --query ingestionJob.ingestionJobId --output text)
until s=$(aws bedrock-agent get-ingestion-job --knowledge-base-id "$KB_ID" --data-source-id "$DS_ID" --ingestion-job-id "$JOB" --query ingestionJob.status --output text); [[ $s == COMPLETE || $s == FAILED ]]; do sleep 5; done
aws bedrock-agent get-ingestion-job --knowledge-base-id "$KB_ID" --data-source-id "$DS_ID" --ingestion-job-id "$JOB" --query 'ingestionJob.{status:status,stats:statistics,fail:failureReasons}'
echo "knowledge base: ${KB_ID}"
