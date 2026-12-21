# Runbook: roll back a bad deployment

**When:** a new version of demo-app misbehaves (alerts `DemoAppHighErrorRate` or `DemoAppReplicasMissing`, errors reported, failed smoke test).

**Goal:** return to the previous image as fast as possible, then investigate.

## 1. Confirm what is running

```bash
kubectl -n demo get deploy demo-app -o jsonpath='{.spec.template.spec.containers[0].image}{"\n"}'
kubectl -n demo get pods -o wide
git log --oneline -5 -- gitops/charts/demo-app/values-dev.yaml
```

The image digest in the deployment must match the last commit on `values-dev.yaml`.

## 2. Roll back

```bash
make rollback
```

This reverts the last deploy commit, pushes it, and waits until every pod runs the previous digest. It prints the elapsed time.

Do not use `kubectl rollout undo` or edit the deployment by hand: Argo CD self-heals and would restore what Git says within 30 seconds.

## 3. Check

```bash
curl -s http://<public-ip>/        # "version" must show the previous build
kubectl -n argocd get application demo-app   # Synced, Healthy
```

## 4. Afterwards

- Keep the bad commit reverted until the fix is merged; the next CI build will deploy the fix.
- Write down what happened, how it was detected and how long the rollback took.
