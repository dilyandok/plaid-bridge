#!/usr/bin/env bash
#
# deploy.sh — publish the bridge and the legal pages to S3 + CloudFront.
#
# Cache policy is deliberately split. The legal pages get a short TTL because a
# correction to a privacy policy should reach people in minutes, not hours. The bridge
# page gets a long TTL because it never changes and is on the critical path of a bank
# consent flow, where a cache miss is a user staring at a spinner mid-authentication.
#
#   export BRIDGE_BUCKET=...            # BucketName output of infra.yaml
#   export BRIDGE_DISTRIBUTION_ID=...   # DistributionId output of infra.yaml
#   AWS_PROFILE=moneybox ./deploy.sh

set -euo pipefail

: "${BRIDGE_BUCKET:?set BRIDGE_BUCKET (see infra.yaml outputs)}"
: "${BRIDGE_DISTRIBUTION_ID:?set BRIDGE_DISTRIBUTION_ID (see infra.yaml outputs)}"
export AWS_PROFILE="${AWS_PROFILE:-moneybox}"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Publishing to s3://$BRIDGE_BUCKET"

aws s3 sync "$HERE/eb" "s3://$BRIDGE_BUCKET/eb" \
  --delete --content-type "text/html; charset=utf-8" \
  --cache-control "public, max-age=3600"

for page in privacy terms; do
  aws s3 sync "$HERE/$page" "s3://$BRIDGE_BUCKET/$page" \
    --delete --content-type "text/html; charset=utf-8" \
    --cache-control "public, max-age=300"
done

echo "Invalidating CloudFront $BRIDGE_DISTRIBUTION_ID"
aws cloudfront create-invalidation \
  --distribution-id "$BRIDGE_DISTRIBUTION_ID" \
  --paths '/eb/*' '/privacy/*' '/terms/*' \
  --query 'Invalidation.Id' --output text

echo "Done."
