# AWS EKS DevSecOps & GitOps Platform

A portfolio project that provisions a development EKS environment with Terraform, validates a Python application in Jenkins, scans it with SonarQube and Trivy, publishes versioned images to GitHub Container Registry (GHCR), and deploys through Helm and Argo CD.

> **Lab/cost notice:** This project creates billable AWS resources (EKS control plane, EC2 nodes, NAT Gateway, public IPv4 addresses, and related networking). Deploy only when needed and follow the cleanup guide.

## Architecture

```text
Developer push to GitHub
        |
        v  GitHub webhook
     Jenkins --------------------> SonarQube quality gate
        |                                  |
        | pytest                           | pass/fail
        | Docker build                     |
        | Trivy CRITICAL scan <------------+
        |
        +---- publish versioned image ----> GHCR
        |
        +---- update Helm values in Git
                       |
                       v
                  Argo CD detects commit
                       |
                       v
                  Helm release on EKS
                  automated sync/prune/self-heal
```

## What is included

- Reusable Terraform modules for VPC, IAM roles, and EKS managed node group.
- S3 remote state with bucket versioning and native Terraform lockfile (`use_lockfile = true`).
- Small Flask app with pytest tests and a non-root Docker image.
- Jenkins pipeline: tests, SonarQube analysis/quality gate, Docker build, Trivy CRITICAL scan, GHCR publishing, and GitOps image-tag update.
- Helm chart and Argo CD Application with automated sync, pruning, and self-healing.
- Local Jenkins + SonarQube Docker Compose setup and build/cleanup documentation.

## Prerequisites

- AWS account and an IAM identity allowed to create the listed networking, IAM, EKS, and S3 resources.
- AWS CLI v2, Terraform **1.11 or later**, kubectl, Docker with Compose, Git, and Helm 3.
- GitHub repository and a GitHub Personal Access Token for GHCR and repository write-back.
- A Jenkins URL reachable by GitHub for webhook delivery. A localhost-only Jenkins URL cannot receive GitHub webhooks.

Terraform uses AWS provider 6.x. The example EKS version is Kubernetes 1.37; confirm availability in your target AWS Region before applying. See the [EKS version lifecycle](https://docs.aws.amazon.com/eks/latest/userguide/kubernetes-versions.html).

## Quick start

1. Create an empty GitHub repository named `eks-devsecops-gitops-platform` and push this project to its `main` branch.
2. Follow [`docs/BUILD-GUIDE.md`](docs/BUILD-GUIDE.md) in order. It explains AWS state bootstrap, EKS deployment, Jenkins credentials, SonarQube setup, GitHub webhook, Argo CD installation, and end-to-end verification.
3. Review [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) and [`docs/TROUBLESHOOTING.md`](docs/TROUBLESHOOTING.md) when needed.

Commands in the guide use Bash syntax and work in Linux, WSL, or Git Bash. Do not commit credentials, `.tfvars` files containing personal values, Terraform state, PATs, or kubeconfig files.

## Repository layout

```text
app/                         Flask application, tests, Dockerfile
terraform/bootstrap-state/   S3 state-bucket bootstrap (local state)
terraform/modules/           Reusable network, IAM, and EKS modules
terraform/environments/dev/  Development root module with S3 backend
charts/demo-app/             Helm chart
argocd/dev/                  Argo CD Application
scripts/                     Small automation helpers
tools/jenkins/                Jenkins + SonarQube local lab Compose setup
Jenkinsfile                  CI, security gates, image publish, GitOps update
sonar-project.properties     SonarQube project configuration
docs/                        Build, architecture, and troubleshooting guides
```

## Expected delivery flow

A successful `main`-branch pipeline publishes an immutable tag (`BUILD_NUMBER-shortSHA`) and updates `charts/demo-app/values.yaml`. Argo CD then syncs the Git change to EKS. The `[skip ci]` commit message prevents the GitOps write-back from starting an unnecessary second build.

## Security notes

- Use a dedicated least-privilege AWS IAM role for real environments; the broad permissions sometimes used for a learning account are not production guidance.
- Restrict EKS public API access to your current public IP `/32` in `terraform.tfvars`.
- GHCR packages are private by default. Make the package public for this demo or configure an image pull secret as described in the build guide.
- The local Jenkins Compose file mounts the Docker socket. Anyone controlling that Jenkins instance can effectively control the Docker host; use only for a trusted lab, not a shared or production controller.
- Never store credentials in Git. Use Jenkins Credentials and AWS environment/role-based credentials.

## Cleanup

Destroy the EKS/VPC stack when finished. See the final section of [`docs/BUILD-GUIDE.md`](docs/BUILD-GUIDE.md) for the correct order, including safe handling of the versioned S3 state bucket.

## License

MIT. See [`LICENSE`](LICENSE).
