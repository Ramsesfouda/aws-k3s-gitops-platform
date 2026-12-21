# ADR 0003: No SSH, SSM only

## Status

Accepted

## Context

An open SSH port and a public Kubernetes API are the two most common ways into a small cluster. SSH also means managing and rotating keys.

## Decision

- No key pair on the instance, and no inbound rule other than HTTP 80 from allowed CIDRs.
- Shell access through SSM Session Manager, authenticated and logged by AWS IAM.
- Kubernetes API access through SSM port forwarding to `localhost:6443`. The API is never exposed.
- The instance role holds a single managed policy: `AmazonSSMManagedInstanceCore`.
- IMDSv2 is required, with a hop limit of 1 so containers cannot read the instance credentials.

## Consequences

- Nothing to scan or brute-force from the internet except the demo app.
- Access is tied to IAM identities and recorded in AWS, not to shared keys.
- Admins need the AWS CLI and the Session Manager plugin.
- The admin kubeconfig is fetched through SSM command output. That is acceptable for a single-user lab; production access should use short-lived, identity-based credentials.
