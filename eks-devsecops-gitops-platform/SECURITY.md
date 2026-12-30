# Security policy

This is a learning project. Do not use the lab configuration as-is for production.

- Report vulnerabilities in this repository through a private GitHub Security Advisory where available.
- Never open a public issue containing credentials, access tokens, account IDs, or customer information.
- Rotate any credential accidentally committed to Git immediately; deleting the commit is not sufficient.
- Keep Jenkins and SonarQube behind authentication and HTTPS. Do not expose the Docker-socket-enabled Jenkins controller to untrusted users.
- Restrict AWS permissions and EKS API access. Review AWS charges and remove unused resources.
