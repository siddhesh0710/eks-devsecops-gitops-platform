# End-to-end build guide

Follow the phases in order. The project creates billable EKS, EC2, NAT Gateway, EIP, and networking resources. Use a dedicated lab account where possible and destroy the dev stack when finished.

## 0. Install tools and prepare GitHub

Install AWS CLI v2, Terraform 1.11+, kubectl, Docker + Compose, Git, and Helm 3. Verify:

```bash
aws --version
terraform version
kubectl version --client
helm version
docker version
docker compose version
```

Before provisioning AWS, run the app tests locally:

```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r app/requirements-dev.txt
PYTHONPATH=app pytest app/tests -q --cov=app/src --cov-report=term-missing
deactivate
```

Build and smoke-test the container locally:

```bash
docker build --build-arg VCS_URL="https://github.com/YOUR_GITHUB_USERNAME/eks-devsecops-gitops-platform" -f app/Dockerfile -t eks-devsecops-demo:local app
docker run --rm -p 5000:5000 eks-devsecops-demo:local
```

In another terminal, test `curl http://127.0.0.1:5000/health` and stop the container with `Ctrl+C`.

Create an empty GitHub repository named `eks-devsecops-gitops-platform`. Push the project to its `main` branch. Commands in this guide assume Bash (Linux, WSL, or Git Bash):

```bash
git init -b main
git add .
git commit -m "Add EKS DevSecOps GitOps platform"
git remote add origin https://github.com/YOUR_GITHUB_USERNAME/eks-devsecops-gitops-platform.git
git push -u origin main
```

Replace `YOUR_GITHUB_USERNAME` in `Jenkinsfile`, `charts/demo-app/values.yaml`, and `argocd/dev/application.yaml` before the first push.

## 1. Configure AWS and choose your API access IP

```bash
aws configure
aws sts get-caller-identity
export AWS_REGION="ap-south-1"
export TF_STATE_BUCKET="YOUR_GLOBALLY_UNIQUE_STATE_BUCKET_NAME"
```

Find your current public IP and use it as a `/32` CIDR. Do not use `0.0.0.0/0`:

```bash
curl -s https://checkip.amazonaws.com
```

Copy `terraform/environments/dev/terraform.tfvars.example` to `terraform/environments/dev/terraform.tfvars`, then replace `YOUR_PUBLIC_IP/32` with your IP (for example, `203.0.113.10/32`). `terraform.tfvars` is ignored by Git.

## 2. Bootstrap the S3 state bucket first

The bootstrap root uses local state because the remote state bucket does not exist yet. Run these commands before initializing the dev backend:

```bash
terraform fmt -recursive terraform
terraform -chdir=terraform/bootstrap-state init
terraform -chdir=terraform/bootstrap-state validate
terraform -chdir=terraform/bootstrap-state plan \
  -var="bucket=${TF_STATE_BUCKET}" -var="region=${AWS_REGION}"
terraform -chdir=terraform/bootstrap-state apply \
  -var="bucket=${TF_STATE_BUCKET}" -var="region=${AWS_REGION}"
```

The apply creates the encrypted, versioned S3 bucket and blocks public access. Keep the bootstrap local state file in a safe location; do not commit it. Terraform will generate `.terraform.lock.hcl` provider lock files during `init`; commit those lock files to Git for repeatable provider selection.

## 3. Initialize the dev S3 backend and deploy EKS

Only after the bootstrap apply has succeeded, initialize the dev Terraform root:

```bash
terraform -chdir=terraform/environments/dev init \
  -backend-config="bucket=${TF_STATE_BUCKET}" \
  -backend-config="key=eks-devsecops/dev/terraform.tfstate" \
  -backend-config="region=${AWS_REGION}" \
  -backend-config="use_lockfile=true"

terraform -chdir=terraform/environments/dev validate
terraform -chdir=terraform/environments/dev plan -var="aws_region=${AWS_REGION}"
terraform -chdir=terraform/environments/dev apply -var="aws_region=${AWS_REGION}"
```

Confirm the plan contains the expected VPC, subnets, IGW, NAT Gateway, IAM roles, EKS control plane, and managed node group. Do not approve an unexpected plan.

Configure kubectl:

```bash
CLUSTER_NAME=$(terraform -chdir=terraform/environments/dev output -raw cluster_name)
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"
kubectl get nodes
kubectl get pods -A
```

Wait until the managed nodes show `Ready`. The cluster uses Kubernetes 1.37 in the example; if that version is not available in your target Region, set `cluster_version` to a currently supported version before apply.

## 4. Start local Jenkins and SonarQube

The provided Compose setup is for a trusted local lab. Jenkins mounts `/var/run/docker.sock`; do not expose this controller to untrusted users.

For Linux, set the socket group ID in `tools/jenkins/.env`:

```bash
cp tools/jenkins/.env.example tools/jenkins/.env
stat -c '%g' /var/run/docker.sock
# Put the returned numeric group ID in tools/jenkins/.env as DOCKER_GID=...
```

For Docker Desktop, `DOCKER_GID=0` commonly works. Start the stack:

```bash
docker compose -f tools/jenkins/compose.yaml up -d --build
docker compose -f tools/jenkins/compose.yaml ps
docker compose -f tools/jenkins/compose.yaml logs -f jenkins
```

Open Jenkins at `http://localhost:8080` and complete the initial setup wizard. SonarQube is at `http://localhost:9000`; complete its first-login password change. For Linux hosts running SonarQube, if startup reports a virtual-memory map limit issue, set `vm.max_map_count=524288` on the Docker host as required by SonarQube's installation guidance.

## 5. Configure SonarQube in Jenkins

1. In SonarQube, create a project with key `eks-devsecops-gitops-platform` and generate a project analysis token.
2. In Jenkins, go to **Manage Jenkins → Tools**. Add a SonarQube Scanner installation named exactly `SonarScanner`; enable automatic installation.
3. Go to **Manage Jenkins → System → SonarQube servers**. Add a server named exactly `SonarQube`, URL `http://sonarqube:9000`, and store the token as Jenkins Secret Text credential (for example, ID `sonar-token`).
4. In SonarQube, add a webhook pointing to `https://YOUR_PUBLIC_JENKINS_URL/sonarqube-webhook/`. The Jenkins URL must be reachable from SonarQube and webhook requests must reach Jenkins.
5. Configure a Quality Gate in SonarQube. The pipeline waits up to five minutes and fails if the gate fails or times out.

## 6. Configure Jenkins credentials and pipeline

Create GitHub Personal Access Tokens with only the permissions required for this repository. For a classic PAT, GHCR publishing needs `write:packages` (and `read:packages` for pulls); repository write-back needs repository Contents write access. If the repository/package is private, grant the corresponding read permissions too.

Create these Jenkins credentials using the exact IDs:

| Credential ID | Jenkins type | Contents |
|---|---|---|
| `ghcr-credentials` | Username with password | GitHub username + PAT with GHCR package write permission |
| `github-write-token` | Secret text | PAT allowed to push the chart values commit to this repository |
| `sonar-token` | Secret text | SonarQube project token, referenced by the SonarQube server configuration |

Create a **Multibranch Pipeline** job connected to your GitHub repository. Set the Jenkinsfile path to `Jenkinsfile`. Ensure the GitHub Branch Source/GitHub plugin is installed and configure the GitHub webhook at:

```text
https://YOUR_PUBLIC_JENKINS_URL/github-webhook/
```

In GitHub repository **Settings → Webhooks**, add that URL, choose `application/json`, and enable push events. A Jenkins instance available only at `localhost` will not receive GitHub's webhook; use an HTTPS-reachable controller or a secure temporary tunnel for a lab.

The Jenkinsfile is set to publish and update GitOps only from branch `main`. It runs test, SonarQube, Docker build, and Trivy stages for other branches as well. Replace the `YOUR_GITHUB_USERNAME` placeholders in the Jenkinsfile before running.

## 7. Run the first pipeline and publish the image

Push a small change to the `main` branch. The pipeline should:

1. Run pytest and publish JUnit/coverage reports.
2. Run SonarQube analysis and wait for the Quality Gate.
3. Build the image.
4. Run Trivy with `--severity CRITICAL --exit-code 1` (a critical finding blocks publication).
5. Publish `BUILD_NUMBER-shortSHA` and `latest` tags to GHCR.
6. Update the Helm chart image repository/tag and push a `[skip ci]` commit.

In GitHub, open the package under your user/organization's **Packages**. GHCR packages are private by default. For the simplest lab setup, change the package visibility to **Public**. If you keep it private, create a pull secret in the `demo-app` namespace and set `imagePullSecrets` in the Helm values before Argo CD syncs:

```bash
kubectl create namespace demo-app --dry-run=client -o yaml | kubectl apply -f -
read -s -p "GHCR read:packages token: " GHCR_READ_TOKEN
printf '\n'
kubectl -n demo-app create secret docker-registry ghcr-pull \
  --docker-server=ghcr.io \
  --docker-username=YOUR_GITHUB_USERNAME \
  --docker-password="$GHCR_READ_TOKEN"
unset GHCR_READ_TOKEN
```

Then set in `charts/demo-app/values.yaml`:

```yaml
imagePullSecrets:
  - name: ghcr-pull
```

Do not commit the PAT or the secret manifest. Kubernetes Secret data is base64 encoded, not encrypted merely by encoding; use appropriate cluster secret controls for non-lab systems.

## 8. Validate the Helm chart, install Argo CD, and apply the Application

Lint and render the chart locally before creating the Argo CD Application:

```bash
helm lint charts/demo-app
helm template demo-app charts/demo-app --namespace demo-app
```

Install Argo CD into the EKS cluster using the official installation manifest. For repeatable environments, pin a reviewed Argo CD release tag rather than relying indefinitely on `stable`:

```bash
kubectl create namespace argocd
kubectl apply -n argocd -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml
kubectl get pods -n argocd
```

If the GitHub repository is private, register it in Argo CD using a read-only GitHub token. Do not put the token into the Application YAML or commit it.

Update `argocd/dev/application.yaml` with the correct repository URL and apply it:

```bash
kubectl apply -f argocd/dev/application.yaml
kubectl get applications -n argocd
kubectl get pods -n demo-app
kubectl rollout status deployment/demo-app-demo-app -n demo-app
```

Argo CD should report the Application as `Synced` and `Healthy`. The app namespace is created by the Application's `CreateNamespace=true` sync option.

Test the service:

```bash
kubectl -n demo-app port-forward svc/demo-app-demo-app 8080:80
```

In another terminal:

```bash
curl http://127.0.0.1:8080/
curl http://127.0.0.1:8080/health
```

## 9. Verify GitOps behavior

- Push a code change to `main`; confirm Jenkins publishes a new immutable image tag and updates the Helm values file.
- Confirm Argo CD detects the commit and syncs the new tag.
- Change the replica count directly with `kubectl`; with self-heal enabled, Argo CD should reconcile the live state to the Git desired state.
- Remove a chart-managed object from Git in a test change; with pruning enabled, Argo CD should remove the object on sync. Revert the test change afterward.
- Confirm a failing test, failed SonarQube gate, or Trivy CRITICAL finding blocks image publication.

Record actual pipeline duration from Jenkins build timestamps if you later use any deployment-time improvement metric. Do not claim a measured reduction without before/after measurements.

## 10. Cleanup

1. Delete the Argo CD Application and Argo CD components if no longer needed:

```bash
kubectl delete -f argocd/dev/application.yaml
kubectl delete namespace argocd
```

2. Destroy the EKS and network resources:

```bash
terraform -chdir=terraform/environments/dev destroy
```

3. Stop the local Jenkins/SonarQube containers when finished:

```bash
docker compose -f tools/jenkins/compose.yaml down
```

4. Keep the S3 state bucket until you have finished with Terraform. The bucket is versioned and contains the dev state object and potentially lockfile history. To remove it, first delete all object versions and delete markers in the S3 console (or with a carefully reviewed S3 API script), then destroy the bootstrap bucket:

```bash
terraform -chdir=terraform/bootstrap-state destroy \
  -var="bucket=${TF_STATE_BUCKET}" -var="region=${AWS_REGION}"
```

Do not delete the state bucket before destroying the dev stack; doing so removes Terraform's ability to manage the deployed resources cleanly.
