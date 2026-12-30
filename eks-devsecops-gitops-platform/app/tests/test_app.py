from src.app import create_app


def test_home_returns_service_name_and_version(monkeypatch):
    monkeypatch.setenv("APP_VERSION", "test-build")
    client = create_app().test_client()

    response = client.get("/")

    assert response.status_code == 200
    body = response.get_json()
    assert body["service"] == "eks-devsecops-gitops-platform"
    assert body["version"] == "test-build"


def test_health_endpoint_is_healthy():
    client = create_app().test_client()

    response = client.get("/health")

    assert response.status_code == 200
    assert response.get_json() == {"status": "healthy"}


def test_unknown_route_returns_404():
    client = create_app().test_client()

    response = client.get("/not-found")

    assert response.status_code == 404
