# Troubleshooting

| Symptom | Likely cause | Check / fix |
|---|---|---|
| `terraform init` cannot find S3 bucket | Bootstrap apply was skipped or bucket/region is wrong | Complete Phase 2 of the build guide first; verify `aws s3api head-bucket --bucket "$TF_STATE_BUCKET"`. |
| Terraform lock error | Another Terraform process holds the lock | Confirm no plan/apply is running. Do not force-unlock unless you verified the lock is stale and know the lock ID. |
| EKS nodes are not `Ready` | Node role, subnet route, NAT, or cluster access issue | Check `aws eks describe-nodegroup`, VPC private route table, NAT health, and `kubectl get nodes`. |
| Cannot reach EKS API | Public CIDR does not include current IP, or kubeconfig context is wrong | Update `public_access_cidrs` to current public IP/32, apply, then rerun `aws eks update-kubeconfig`. |
| Jenkins cannot run Docker commands | Container lacks permission to Docker socket | Set `DOCKER_GID` to the host socket group ID and recreate Jenkins; inspect `docker exec devsecops-jenkins ls -l /var/run/docker.sock`. |
| GitHub webhook does not trigger Jenkins | Jenkins URL is localhost/private or webhook path is wrong | Use a public HTTPS URL and `/github-webhook/`; inspect GitHub webhook delivery logs. |
| SonarQube quality-gate stage times out | SonarQube webhook is missing or incorrect | Configure `/sonarqube-webhook/` in SonarQube and verify Jenkins is reachable from SonarQube. |
| Trivy stage cannot see image | Docker socket not mounted into Trivy container | Keep the socket mount and `DOCKER_HOST=unix:///var/run/docker.sock`; ensure Jenkins can run Docker. |
| Trivy blocks pipeline | CRITICAL vulnerabilities found | Inspect Trivy output, update vulnerable base/dependency packages, rebuild, and scan again. Do not suppress the gate just to make the build green. |
| GHCR push denied | PAT lacks package write scope or credentials ID is wrong | Verify `ghcr-credentials`, GitHub username, PAT scopes, and package permissions. |
| Pod reports `ImagePullBackOff` | Package is private or image repository/tag is wrong | Make package public or create `ghcr-pull` and set `imagePullSecrets`; inspect `kubectl describe pod`. |
| Argo CD cannot fetch Git | Wrong repo URL or private repo is not registered | Check `argocd/dev/application.yaml`; register a read-only repo credential if private. |
| Argo app `OutOfSync` | Git changed but sync failed or Auto Sync is blocked | Check `kubectl describe application -n argocd demo-app-dev` and Argo CD events/logs. |
