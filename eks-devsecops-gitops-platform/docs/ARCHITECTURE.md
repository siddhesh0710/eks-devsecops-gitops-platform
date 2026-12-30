# Architecture

## Logical flow

1. A developer pushes application or infrastructure changes to GitHub.
2. GitHub sends a push webhook to Jenkins.
3. Jenkins runs pytest and produces a coverage report.
4. Jenkins submits analysis to SonarQube and waits for the configured quality gate.
5. Jenkins builds a container image and runs Trivy. A CRITICAL finding returns a non-zero exit code and blocks publication.
6. On `main`, Jenkins authenticates to GHCR and publishes both an immutable build/SHA tag and `latest`.
7. Jenkins updates the image repository/tag in `charts/demo-app/values.yaml` and pushes a `[skip ci]` Git commit.
8. Argo CD observes the chart change and synchronizes the Helm release. `prune` removes resources deleted from Git; `selfHeal` reverts live-cluster drift.

## AWS layout

- One VPC split across two Availability Zones.
- Two public subnets route to an Internet Gateway.
- Two private subnets host EKS managed worker nodes.
- One NAT Gateway gives private nodes outbound connectivity to pull external images and packages. A single NAT is a learning-cost trade-off, not multi-AZ high availability.
- EKS API private access is enabled; public access is restricted to `public_access_cidrs`.
- IAM module creates separate cluster and worker-node roles with AWS-managed baseline policies.
- Terraform state is stored in an S3 bucket with versioning and server-side encryption. `use_lockfile = true` enables native S3 state locking.

## Trust boundaries and credentials

- AWS credentials are supplied to Terraform through the AWS CLI profile, environment, or role; never hard-code them.
- Jenkins stores the GHCR PAT and GitHub write token in its Credentials store.
- SonarQube token is stored in Jenkins global SonarQube server configuration.
- Argo CD reads the Git repository. A public repository needs no Git credential; a private repository must be registered with Argo CD using a read-only credential.
- GHCR packages are private by default. For the simple lab path, change package visibility to public. For private packages, create a `docker-registry` secret in the target namespace and set its name under Helm `imagePullSecrets`.

## Deliberate scope

This repository targets one development environment. It does not claim a production environment, ALB/ACM ingress, HPA, Prometheus/Grafana monitoring, or multi-AZ NAT resilience. Add those only as separate, tested extensions.
