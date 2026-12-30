terraform {
  backend "s3" {
    # Bucket, key, and region are supplied during `terraform init`.
    use_lockfile = true
    encrypt      = true
  }
}
