#!/usr/bin/env bash
# AWS Context を作る：Glue の自動検出を有効にし、取り込み用のロール 2 つ、接続 2 本（Glue、ナレッジベース）、Agent context を作る。
# 問い合わせは呼び出した人の権限で行う（data access role は使わない）。手順は AWS Context User Guide の API の手順に沿う
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh
export AWS_PAGER=""
KB_ID=$(cat .kb_id)
KB_ARN="arn:aws:bedrock:${AWS_REGION}:${ACCOUNT_ID}:knowledge-base/${KB_ID}"
CATALOG_ARN="arn:aws:glue:${AWS_REGION}:${ACCOUNT_ID}:catalog"

# 1. Glue の自動検出（オンのアカウントでないと Glue はメタデータを Context に送らない）
aws glue put-catalog-discovery --mode OPTED_IN >/dev/null
aws glue get-catalog-discovery --query Mode --output text

# 2. 取り込み用のロール（Glue 用、ナレッジベース用）
aws iam create-role --role-name regrowth-ctx-glue-ingest --assume-role-policy-document "{
 \"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"Service\":\"glue.amazonaws.com\"},\"Action\":\"sts:AssumeRole\",
 \"Condition\":{\"StringEquals\":{\"aws:SourceAccount\":\"${ACCOUNT_ID}\"},\"ArnLike\":{\"aws:SourceArn\":[\"${CATALOG_ARN}\",\"${CATALOG_ARN}/*\"]}}}]}" >/dev/null 2>&1 || true
aws iam put-role-policy --role-name regrowth-ctx-glue-ingest --policy-name ingest --policy-document "{
 \"Version\":\"2012-10-17\",\"Statement\":[
  {\"Effect\":\"Allow\",\"Action\":\"context:IngestAgentContext\",\"Resource\":\"*\",
   \"Condition\":{\"ArnLike\":{\"context:SourceArn\":[\"${CATALOG_ARN}\",\"${CATALOG_ARN}/*\",\"arn:aws:glue:${AWS_REGION}:${ACCOUNT_ID}:connection/*\"]},
                  \"StringEquals\":{\"aws:ResourceAccount\":\"\${aws:PrincipalAccount}\"}}},
  {\"Effect\":\"Allow\",\"Action\":\"glue:SendMetadata\",\"Resource\":\"${CATALOG_ARN}\"}]}"

aws iam create-role --role-name regrowth-ctx-kb-ingest --assume-role-policy-document "{
 \"Version\":\"2012-10-17\",\"Statement\":[{\"Effect\":\"Allow\",\"Principal\":{\"Service\":\"bedrock.amazonaws.com\"},\"Action\":\"sts:AssumeRole\",
 \"Condition\":{\"StringEquals\":{\"aws:SourceAccount\":\"${ACCOUNT_ID}\"},\"ArnLike\":{\"aws:SourceArn\":\"${KB_ARN}\"}}}]}" >/dev/null 2>&1 || true
aws iam put-role-policy --role-name regrowth-ctx-kb-ingest --policy-name ingest --policy-document "{
 \"Version\":\"2012-10-17\",\"Statement\":[
  {\"Effect\":\"Allow\",\"Action\":\"context:IngestAgentContext\",\"Resource\":\"*\",\"Condition\":{\"ArnEquals\":{\"context:SourceArn\":\"${KB_ARN}\"}}},
  {\"Effect\":\"Allow\",\"Action\":\"bedrock:SendKnowledgeBaseEntities\",\"Resource\":\"${KB_ARN}\"}]}"
sleep 10

# 3. 接続（作成は非同期。ACTIVE になるまで待つ）
wait_conn() { until s=$(aws context get-connection --connection-id "$1" --query status --output text); [[ $s == ACTIVE || $s == FAILED ]]; do sleep 10; done; echo "$1 $s"; }
if [[ ! -f .conn_glue ]]; then
  aws context create-connection --name regrowth-shop-catalog \
    --data-source "{\"type\":\"GLUE_DATA_CATALOG\",\"location\":{\"arn\":\"${CATALOG_ARN}\"}}" \
    --scope '{"selectors":[{"path":[{"level":"glueService","id":"GLUE"}]}]}' \
    --ingestion-config "{\"roleArn\":\"arn:aws:iam::${ACCOUNT_ID}:role/regrowth-ctx-glue-ingest\"}" \
    --query id --output text > .conn_glue
fi
if [[ ! -f .conn_kb ]]; then
  aws context create-connection --name regrowth-policies \
    --data-source "{\"type\":\"BEDROCK_KNOWLEDGE_BASE\",\"location\":{\"arn\":\"${KB_ARN}\"}}" \
    --ingestion-config "{\"roleArn\":\"arn:aws:iam::${ACCOUNT_ID}:role/regrowth-ctx-kb-ingest\"}" \
    --query id --output text > .conn_kb
fi
wait_conn "$(cat .conn_glue)"; wait_conn "$(cat .conn_kb)"

# 4. Agent context（Glue は Data オントロジー、ナレッジベースは Enterprise と Business Process）
O="arn:aws:context:${AWS_REGION}::ontology"
if [[ ! -f .agent_context ]]; then
  aws context create-agent-context --name regrowth-shop --description "架空の EC ショップ（re:Growth デモ用）" \
    --connection-mappings "[
      {\"connectionId\":\"$(cat .conn_glue)\",\"type\":\"GLUE_DATA_CATALOG\",\"ontologyMappings\":[{\"ontologyId\":\"${O}/data\"}]},
      {\"connectionId\":\"$(cat .conn_kb)\",\"type\":\"BEDROCK_KNOWLEDGE_BASE\",\"ontologyMappings\":[{\"ontologyId\":\"${O}/enterprise\"},{\"ontologyId\":\"${O}/business-process\"}]}]" \
    --query id --output text > .agent_context
fi
aws context get-agent-context --agent-context-id "$(cat .agent_context)" --output json | jq '{id, name, status}'
