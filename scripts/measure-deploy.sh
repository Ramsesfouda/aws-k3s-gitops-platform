#!/usr/bin/env bash
# Measure how long a deployment takes, from the commit that changed the image digest
# in Git to the moment every demo-app pod runs that digest and is ready.
#
# Run it right after a deploy commit lands on main (CI promotion, or scripts/rollback.sh).
# Needs kubectl access to the cluster (see scripts/get-kubeconfig.sh).
set -euo pipefail

ns="demo"
deploy="demo-app"
values="gitops/charts/demo-app/values-dev.yaml"

cd "$(dirname "$0")/.."
git fetch --quiet origin main

commit="$(git log -1 --format=%H origin/main -- "$values")"
commit_ts="$(git log -1 --format=%ct "$commit")"
digest="$(git show "origin/main:$values" | sed -n 's/^[[:space:]]*digest:[[:space:]]*"\{0,1\}\([^"]*\)"\{0,1\}[[:space:]]*$/\1/p')"

if [[ -z "$digest" ]]; then
  echo "No digest in $values yet: push a change to app/ first." >&2
  exit 1
fi

echo "Deploy commit: ${commit:0:7} ($(date -d "@$commit_ts" '+%H:%M:%S'))"
echo "Waiting for $deploy to run $digest"

until kubectl -n "$ns" get deploy "$deploy" \
  -o jsonpath='{.spec.template.spec.containers[0].image}' 2>/dev/null | grep -q "$digest"; do
  sleep 1
done
kubectl -n "$ns" rollout status "deploy/$deploy" --timeout=600s >/dev/null

end_ts="$(date +%s)"
echo "Commit to all pods ready: $((end_ts - commit_ts)) s"
