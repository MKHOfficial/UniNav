import asyncio
from io import BytesIO
from unittest.mock import Mock
from uuid import uuid4

import cv2
import numpy as np
import pytest
from fastapi import HTTPException, UploadFile
from fastapi.testclient import TestClient

import auth_api
from main import (
    MAX_IMAGE_BYTES,
    NODES,
    RouteRequest,
    astar,
    buildings,
    calculate_route,
    destinations,
    map_layout,
    recognize_landmark,
    start_nodes,
    app,
)

client = TestClient(app)


@pytest.fixture
def auth_database(monkeypatch):
    database_name = f"uninav_test_{uuid4().hex}"
    monkeypatch.setenv("UNINAV_MONGODB_DATABASE", database_name)
    with auth_api._database() as database:
        yield database
    database.client.drop_database(database_name)


def mock_google_identity(
    monkeypatch,
    email="student@gmail.com",
    subject="google-subject-123",
    name="Campus Test User",
):
    identity = {"email": email, "subject": subject, "name": name}
    monkeypatch.setattr(
        auth_api,
        "_verify_google_identity",
        Mock(return_value=identity),
    )
    return identity


def test_google_identity_verification_uses_configured_audience(monkeypatch):
    monkeypatch.setenv("UNINAV_GOOGLE_CLIENT_ID", "web-client-id")

    verifier = Mock(
        return_value={
            "email": "Student@GMAIL.COM",
            "email_verified": True,
            "sub": "google-subject-123",
            "name": "Campus Test User",
        }
    )

    monkeypatch.setattr(auth_api.id_token, "verify_oauth2_token", verifier)

    identity = auth_api._verify_google_identity("signed-google-id-token")

    assert verifier.call_args.args[0] == "signed-google-id-token"
    assert isinstance(verifier.call_args.args[1], auth_api.GoogleAuthRequest)
    assert verifier.call_args.kwargs["audience"] == "web-client-id"
    assert identity == {
        "email": "student@gmail.com",
        "subject": "google-subject-123",
        "name": "Campus Test User",
    }


def test_google_identity_accepts_uog_email(monkeypatch):
    verifier = Mock(
        return_value={
            "email": "23014119-050@uog.edu.pk",
            "email_verified": True,
            "sub": "uog-google-subject",
            "name": "Batch 23 Student",
        }
    )
    monkeypatch.setattr(auth_api.id_token, "verify_oauth2_token", verifier)

    identity = auth_api._verify_google_identity("signed-google-id-token")

    assert identity == {
        "email": "23014119-050@uog.edu.pk",
        "subject": "uog-google-subject",
        "name": "Batch 23 Student",
    }


def test_google_identity_rejects_unverified_email(monkeypatch):
    verifier = Mock(
        return_value={
            "email": "student@gmail.com",
            "email_verified": False,
            "sub": "google-subject-123",
        }
    )
    monkeypatch.setattr(
        auth_api.id_token,
        "verify_oauth2_token",
        verifier,
    )

    with pytest.raises(HTTPException) as error:
        auth_api._verify_google_identity("signed-google-id-token")

    assert error.value.status_code == 401


def test_university_placeholder_urls_are_documented_and_explicit():
    integration = client.get("/api/university/v1/integration")
    assert integration.status_code == 200
    integration_data = integration.json()
    assert integration_data["mode"] == "placeholder"
    assert integration_data["configured"] is False
    assert integration_data["endpoints"]["login"] == (
        "/api/university/v1/auth/login"
    )

    campuses = client.get("/api/university/v1/campuses")
    assert campuses.status_code == 200
    assert campuses.json()["is_demo_data"] is True
    assert campuses.json()["campuses"][0]["name"] == "Hafiz Hayat Campus"

    auth_config = client.get("/api/university/v1/auth/config")
    assert auth_config.status_code == 200
    assert auth_config.json()["login_enabled"] is False


@pytest.mark.parametrize(
    "path,method",
    [
        ("/api/university/v1/auth/callback", "get"),
        ("/api/university/v1/student/profile", "get"),
        ("/api/university/v1/directory", "get"),
    ],
)
def test_university_service_placeholders_return_not_configured(path, method):
    response = getattr(client, method)(path)
    assert response.status_code == 503
    assert response.json()["detail"]["code"] == (
        "university_integration_not_configured"
    )


def test_login_placeholder_rejects_credentials_without_forwarding_or_storing():
    response = client.post("/api/university/v1/auth/login", json={})
    assert response.status_code == 503
    assert response.json()["detail"]["service"] == "authentication"

    credential_attempt = client.post(
        "/api/university/v1/auth/login",
        json={"roll_number": "DEMO-0000", "password": "not-a-real-password"},
    )
    assert credential_attempt.status_code == 422


def test_registration_login_and_session_lifecycle(auth_database, monkeypatch):
    identity = mock_google_identity(monkeypatch)
    payload = {
        "name": "Campus Test User",
        "phone_number": "0300-1234567",
        "email": "Student@GMAIL.COM",
        "password": "a-test-only-password",
        "google_id_token": "test-google-id-token-" * 8,
    }

    registration = client.post("/api/auth/register", json=payload)

    assert registration.status_code == 201
    registered_session = registration.json()
    registered_user = registered_session["user"]
    assert registered_user["name"] == payload["name"]
    assert registered_user["phone_number"] == "+923001234567"
    assert registered_user["email"] == "student@gmail.com"
    assert registered_user["email_format_validated"] is True
    assert registered_user["email_verified"] is True
    assert registered_user["university_verified"] is False
    assert auth_database.users.count_documents({}) == 1

    saved_user = auth_database.users.find_one({"email": "student@gmail.com"})
    session_record = auth_database.auth_sessions.find_one()
    assert saved_user["password_hash"].startswith("$argon2id$")
    assert payload["password"] not in saved_user["password_hash"]
    assert saved_user["google_sub"] == identity["subject"]
    assert registered_session["access_token"] not in session_record["_id"]

    google_login = client.post(
        "/api/auth/google",
        json={"google_id_token": payload["google_id_token"]},
    )
    assert google_login.status_code == 200
    assert google_login.json()["user"]["email_verified"] is True

    login = client.post(
        "/api/auth/login",
        json={
            "email": "student@gmail.com",
            "password": payload["password"],
        },
    )
    assert login.status_code == 200
    token = login.json()["access_token"]

    profile = client.get(
        "/api/auth/me",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert profile.status_code == 200
    assert profile.json()["email"] == "student@gmail.com"
    assert profile.json()["email_verified"] is True

    logout = client.post(
        "/api/auth/logout",
        headers={"Authorization": f"Bearer {token}"},
    )
    assert logout.status_code == 200
    assert client.get(
        "/api/auth/me",
        headers={"Authorization": f"Bearer {token}"},
    ).status_code == 401


@pytest.mark.usefixtures("auth_database")
def test_registration_validates_supported_emails_and_account_details(monkeypatch):
    mock_google_identity(monkeypatch)
    payload = {
        "name": "Campus Test User",
        "phone_number": "03001234567",
        "email": "student@gmail.com",
        "password": "a-test-only-password",
        "google_id_token": "test-google-id-token-" * 8,
    }
    for email in ("student@example.com", "not-an-email"):
        invalid_email = client.post(
            "/api/auth/register",
            json={**payload, "email": email},
        )
        assert invalid_email.status_code == 422

    assert client.post(
        "/api/auth/register",
        json={**payload, "phone_number": "not-a-phone"},
    ).status_code == 422
    assert client.post(
        "/api/auth/register",
        json={**payload, "password": "short"},
    ).status_code == 422

    assert client.post("/api/auth/register", json=payload).status_code == 201
    duplicate_email = client.post(
        "/api/auth/register",
        json={**payload, "phone_number": "03001234568"},
    )
    assert duplicate_email.status_code == 409
    mock_google_identity(monkeypatch, email="another@gmail.com")
    duplicate_phone = client.post(
        "/api/auth/register",
        json={**payload, "email": "another@gmail.com"},
    )
    assert duplicate_phone.status_code == 409

    wrong_password = client.post(
        "/api/auth/login",
        json={"email": payload["email"], "password": "incorrect-password"},
    )
    assert wrong_password.status_code == 401
    assert wrong_password.json()["detail"] == "Email or password is incorrect."


def test_registration_accepts_batch_23_uog_email(auth_database, monkeypatch):
    email = "23014119-050@uog.edu.pk"
    mock_google_identity(monkeypatch, email=email)
    response = client.post(
        "/api/auth/register",
        json={
            "name": "Campus Test User",
            "phone_number": "03001234567",
            "email": email,
            "password": "a-test-only-password",
            "google_id_token": "test-google-id-token-" * 8,
        },
    )

    assert response.status_code == 201
    assert response.json()["user"]["email"] == email
    assert response.json()["user"]["university_verified"] is False


def test_registration_needs_no_email_delivery_configuration(
    auth_database,
    monkeypatch,
):
    mock_google_identity(monkeypatch)
    for key in (
        "UNINAV_SMTP_HOST",
        "UNINAV_SMTP_USERNAME",
        "UNINAV_SMTP_PASSWORD",
        "UNINAV_SMTP_FROM",
    ):
        monkeypatch.delenv(key, raising=False)

    response = client.post(
        "/api/auth/register",
        json={
            "name": "Campus Test User",
            "phone_number": "03001234567",
            "email": "student@gmail.com",
            "password": "a-test-only-password",
            "google_id_token": "test-google-id-token-" * 8,
        },
    )

    assert response.status_code == 201
    assert auth_database.users.count_documents({}) == 1
    assert auth_database["email_verifications"].count_documents({}) == 0


def test_auth_config_reports_format_validation_without_email_verification(
    auth_database,
):
    response = client.get("/api/auth/config")

    assert response.status_code == 200
    assert response.json()["database"] == "MongoDB"
    assert response.json()["database_name"] == auth_database.name
    assert response.json()["email_format_validation_enabled"] is True
    assert response.json()["email_verification_enabled"] is False
    assert response.json()["google_signin_enabled"] is True


def test_google_login_creates_session_for_new_verified_account(
    auth_database,
    monkeypatch,
):
    identity = mock_google_identity(monkeypatch)
    response = client.post(
        "/api/auth/google",
        json={"google_id_token": "test-google-id-token-" * 8},
    )

    assert response.status_code == 200
    session = response.json()
    assert session["user"]["email"] == identity["email"]
    assert session["user"]["name"] == identity["name"]
    assert session["user"]["phone_number"] is None
    assert session["user"]["email_verified"] is True
    assert session["user"]["university_verified"] is False
    assert auth_database.users.count_documents({}) == 1
    saved_user = auth_database.users.find_one({"email": identity["email"]})
    assert saved_user["google_sub"] == identity["subject"]
    assert "password_hash" not in saved_user
    profile = client.get(
        "/api/auth/me",
        headers={"Authorization": f"Bearer {session['access_token']}"},
    )
    assert profile.status_code == 200
    assert profile.json()["email"] == identity["email"]

    password_login = client.post(
        "/api/auth/login",
        json={"email": identity["email"], "password": "unused-password"},
    )
    assert password_login.status_code == 401


def test_registration_requires_google_identity_to_match_form_email(
    auth_database,
    monkeypatch,
):
    mock_google_identity(monkeypatch, email="different@gmail.com")
    response = client.post(
        "/api/auth/register",
        json={
            "name": "Campus Test User",
            "phone_number": "03001234567",
            "email": "student@gmail.com",
            "password": "a-test-only-password",
            "google_id_token": "test-google-id-token-" * 8,
        },
    )

    assert response.status_code == 403
    assert auth_database.users.count_documents({}) == 0


def test_astar_finds_room_205():
    path, distance = astar("entrance", "room_205")
    assert path[0] == "entrance" and path[-1] == "room_205"
    assert distance > 0 and all(node in NODES for node in path)

def test_same_start_and_goal():
    path, distance = astar("entrance", "entrance")
    assert path == ["entrance"] and distance == 0


def test_unknown_route_nodes_are_rejected():
    with pytest.raises(ValueError, match="Unknown start or destination node"):
        astar("not_a_node", "room_205")


def test_destination_filter_is_case_insensitive():
    response = destinations(q="LIBRARY")
    assert [item["id"] for item in response["destinations"]] == ["library"]


def test_catalog_endpoints_describe_demo_data():
    assert buildings()["buildings"][0]["is_demo_data"] is True
    assert [node["id"] for node in start_nodes()["start_nodes"]] == [
        "entrance",
        "junction_west",
        "junction_center",
    ]


def test_map_layout_aligns_destination_ids_and_walkable_edges():
    layout = map_layout()
    nodes = {node["id"]: node for node in layout["nodes"]}
    edges = {
        frozenset((edge["from"], edge["to"]))
        for edge in layout["edges"]
    }

    assert layout["is_demo_data"] is True
    for destination in destinations()["destinations"]:
        assert destination["node_id"] in nodes
    assert nodes["room_205"]["label"] == "Room 205 access"
    assert frozenset(("junction_center", "room_205")) in edges
    path, _ = astar("entrance", "room_205")
    assert all(
        frozenset((start, end)) in edges
        for start, end in zip(path, path[1:])
    )


def test_route_endpoint_returns_complete_navigation_data():
    response = calculate_route(
        RouteRequest(start_node="entrance", destination_id="room_205")
    )
    assert response.path[0] == "entrance"
    assert response.path[-1] == "room_205"
    assert response.distance_m == 46
    assert response.estimated_minutes == 1
    assert response.instructions


def test_route_endpoint_rejects_missing_destination():
    with pytest.raises(HTTPException) as exc_info:
        calculate_route(
            RouteRequest(start_node="entrance", destination_id="missing")
        )
    assert exc_info.value.status_code == 404


def test_route_endpoint_rejects_unknown_start_node():
    with pytest.raises(HTTPException) as exc_info:
        calculate_route(
            RouteRequest(start_node="missing", destination_id="room_205")
        )
    assert exc_info.value.status_code == 400


def test_vision_endpoint_rejects_empty_and_oversized_images():
    empty_upload = UploadFile(filename="empty.png", file=BytesIO(b""))
    with pytest.raises(HTTPException) as empty_error:
        asyncio.run(recognize_landmark(image=empty_upload))
    assert empty_error.value.status_code == 400

    oversized_upload = UploadFile(
        filename="large.png",
        file=BytesIO(b"x" * (MAX_IMAGE_BYTES + 1)),
    )
    with pytest.raises(HTTPException) as oversized_error:
        asyncio.run(recognize_landmark(image=oversized_upload))
    assert oversized_error.value.status_code == 413


def test_vision_endpoint_rejects_invalid_image_data():
    upload = UploadFile(filename="invalid.png", file=BytesIO(b"not an image"))
    with pytest.raises(HTTPException) as exc_info:
        asyncio.run(recognize_landmark(image=upload))
    assert exc_info.value.status_code == 400


def test_vision_endpoint_processes_valid_image():
    pixels = np.random.default_rng(42).integers(
        0,
        256,
        size=(64, 64, 3),
        dtype=np.uint8,
    )
    success, encoded = cv2.imencode(".png", pixels)
    assert success
    upload = UploadFile(
        filename="valid.png",
        file=BytesIO(encoded.tobytes()),
    )

    response = asyncio.run(recognize_landmark(image=upload))

    assert response["status"] == "image_processed"
    assert response["image_width"] == 64
    assert response["image_height"] == 64
    assert response["recognition"] == "reference_database_required"
