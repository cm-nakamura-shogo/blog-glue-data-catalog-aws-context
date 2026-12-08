# 使う前に PROFILE を自分のものに変える。AWS Context も使うなら us-east-1 / us-west-2 / eu-west-1 のどれか
export AWS_PROFILE="${AWS_PROFILE:-CHANGE_ME}"
export AWS_REGION="${AWS_REGION:-us-east-1}"
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
export BUCKET="regrowth-demo-${ACCOUNT_ID}-${AWS_REGION}"
export DB="shop"
export TABLE="orders"
export WG="regrowth-demo"
export TABLE_ARN="arn:aws:glue:${AWS_REGION}:${ACCOUNT_ID}:table/${DB}/${TABLE}"
