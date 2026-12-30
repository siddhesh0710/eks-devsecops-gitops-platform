# Small Flask service used by the CI/CD and GitOps demo.

import os
from flask import Flask, jsonify


def create_app() -> Flask:
    app = Flask(__name__)

    @app.get("/")
    def index():
        return jsonify(
            service="eks-devsecops-gitops-platform",
            message="Hello from the EKS DevSecOps demo application",
            version=os.getenv("APP_VERSION", "local"),
        )

    @app.get("/health")
    def health():
        return jsonify(status="healthy"), 200

    return app
