# ADR 0002: GitOps with Argo CD and promotion by digest

## Status

Accepted

## Context

CI should not need credentials for the cluster, and it must always be possible to answer two questions: what is running right now, and how to go back to what ran before.

Image tags such as `main` or `latest` are mutable: the same tag can point to different images over time, so a tag in Git does not say exactly what runs.

## Decision

- Argo CD runs in the cluster and pulls its desired state from this repository (app of apps in `gitops/apps`).
- CI builds the image, scans it, pushes it, then commits its **digest** (`sha256:...`) to `gitops/charts/demo-app/values-dev.yaml`.
- The chart pulls the image by digest when one is set.
- A rollback is a `git revert` of the deploy commit.
- Argo CD checks Git every 30 seconds instead of the default (about 3 minutes), so measured deployment times reflect the pipeline.

## Consequences

- CI has no access to the cluster: the only thing it can change is Git.
- Every deployment and every rollback is a commit, with an author and a timestamp.
- The image that runs is exactly the one that was scanned.
- Polling every 30 s adds some load on the Git provider; a webhook would remove the delay completely in production.
- CI commits to `main`, so branch protection must allow the GitHub Actions bot to push that one file (or the promotion must go through a pull request).
