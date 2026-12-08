#!/usr/bin/env bash
# デモで作ったものを消す（AWS Context → ナレッジベース → IAM ロール → 用語集 → Glue → Athena → S3 の順）
set -uo pipefail
cd "$(dirname "$0")"; source ./env.sh
export AWS_PAGER=""
if [[ -f .agent_context ]]; then aws context delete-agent-context --agent-context-id "$(cat .agent_context)" && rm -f .agent_context; sleep 30; fi
for f in .conn_glue .conn_kb; do [[ -f $f ]] && aws context delete-connection --connection-id "$(cat $f)" && rm -f $f; done
if [[ -f .kb_id ]]; then aws bedrock-agent delete-knowledge-base --knowledge-base-id "$(cat .kb_id)" >/dev/null && rm -f .kb_id; fi
for r in regrowth-demo-kb-role:s3-read regrowth-ctx-glue-ingest:ingest regrowth-ctx-kb-ingest:ingest; do
  aws iam delete-role-policy --role-name "${r%%:*}" --policy-name "${r##*:}" 2>/dev/null; aws iam delete-role --role-name "${r%%:*}" 2>/dev/null
done
if [[ -f .glossary_id ]]; then
  GID=$(cat .glossary_id)
  for id in $(aws glue list-glossary-terms --glossary-identifier "$GID" --query 'Items[].Id' --output text); do
    aws glue disassociate-glossary-terms --asset-identifier "$TABLE_ARN" --glossary-term-identifiers "$id" 2>/dev/null
    for col in ordered_at amount tax_amount status is_test; do
      aws glue disassociate-glossary-terms --asset-identifier "$TABLE_ARN" --iterable-form-name columns --item-identifier "$col" --glossary-term-identifiers "$id" 2>/dev/null
    done
    aws glue delete-glossary-term --identifier "$id"
  done
  aws glue delete-glossary --identifier "$GID" && rm -f .glossary_id
fi
aws glue delete-table --database-name "$DB" --name "$TABLE"
aws glue delete-database --name "$DB"
aws athena delete-work-group --work-group "$WG" --recursive-delete-option
aws s3 rb "s3://${BUCKET}" --force
echo "Glue の自動検出（put-catalog-discovery）は OPTED_IN のまま。戻すなら: aws glue put-catalog-discovery --mode OPTED_OUT"
