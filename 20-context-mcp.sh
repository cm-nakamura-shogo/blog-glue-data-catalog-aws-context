#!/usr/bin/env bash
# Claude Code に AWS Context の MCP サーバーを足す。Agent context はコンソールで先に作っておく
# 使い方: ./20-context-mcp.sh <agentContextId>
set -euo pipefail
cd "$(dirname "$0")"; source ./env.sh
AC_ID="${1:?agentContextId を渡してください（Agent context の Integration タブにある）}"
claude mcp add agent-context --scope project \
  -e AWS_PROFILE="$AWS_PROFILE" -e AWS_REGION="$AWS_REGION" \
  -- uvx mcp-proxy-for-aws-cli@latest "https://context-mcp.${AWS_REGION}.api.aws/mcp" \
     --service context-mcp --region "$AWS_REGION" --read-timeout 310 --tool-timeout 360
cat > CLAUDE.md <<MD
# デモ用の設定
- 業務データについて聞かれたら、AWS Context の MCP（agent-context）を使う。agentContextId は ${AC_ID}
MD
claude mcp list
