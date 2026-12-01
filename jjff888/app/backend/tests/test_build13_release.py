from __future__ import annotations


def test_health_endpoints_include_security_headers(client):
    live = client.get("/health/live", headers={"X-Request-ID": "build13-smoke-001"})
    assert live.status_code == 200
    assert live.json() == {"status": "alive"}
    assert live.headers["x-request-id"] == "build13-smoke-001"
    assert live.headers["x-content-type-options"] == "nosniff"
    assert live.headers["x-frame-options"] == "DENY"
    assert live.headers["referrer-policy"] == "no-referrer"
    assert live.headers["cache-control"] == "no-store"
    assert live.headers["pragma"] == "no-cache"

    ready = client.get("/health/ready")
    assert ready.status_code == 200
    assert ready.json() == {"status": "ready", "database": "reachable"}
    assert ready.headers["cache-control"] == "no-store"


def test_openapi_is_available_only_in_nonproduction_configuration(client):
    response = client.get("/openapi.json")
    assert response.status_code == 200
    document = response.json()
    assert document["info"]["title"] == "Khazaen Al-Huda API"
    assert "/health/ready" in document["paths"]
