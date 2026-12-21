#!/usr/bin/env bash
# Roll back the last deployment the GitOps way: revert the deploy commit in Git,
# push it, and let Argo CD bring the previous digest back. Then measure the time.
set -euo pipefail

values="gitops/charts/demo-app/values-dev.yaml"

cd "$(dirname "$0")/.."
git checkout --quiet main
git pull --quiet --ff-only origin main

last_deploy="$(git log -1 --format=%H -- "$values")"
echo "Reverting $(git log -1 --format='%h %s' "$last_deploy")"

git revert --no-edit "$last_deploy"
git push --quiet origin main

exec "$(dirname "$0")/measure-deploy.sh"
