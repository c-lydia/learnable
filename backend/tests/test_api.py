from urllib.parse import parse_qs, urlencode, urlsplit

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, func, select, update

from app.config import Settings
from app.main import COURSE, LESSON, create_app, now
from app.models import Base, BrowserSession, Enrollment, LessonProgress, LoginAttempt, User


class FakeIdentity:
    async def authorization_url(self, state, nonce, verifier):
        return "http://identity.test/auth?" + urlencode({"state": state})

    async def exchange(self, code, nonce, verifier):
        if code == "invalid":
            raise ValueError("Invalid token")
        return {"sub": code, "name": code.title()}


@pytest.fixture
def setup(tmp_path):
    settings = Settings(development=True)
    engine = create_engine(f"sqlite:///{tmp_path / 'test.db'}", connect_args={"check_same_thread": False})
    Base.metadata.create_all(engine)
    app = create_app(settings, engine=engine, provider=FakeIdentity())
    yield app, settings, engine
    engine.dispose()


def sign_in(client, name="alice"):
    start = client.get("/api/v1/auth/login", follow_redirects=False)
    assert start.status_code == 302
    state = parse_qs(urlsplit(start.headers["location"]).query)["state"][0]
    callback = client.get("/api/v1/auth/callback", params={"state": state, "code": name}, follow_redirects=False)
    assert callback.status_code == 303
    assert callback.headers["location"] == "http://localhost:3000"
    me = client.get("/api/v1/me").json()
    client.headers.update({"Origin": "http://localhost:3000", "X-CSRF-Token": me["csrf_token"]})
    return me


def enroll(client):
    response = client.post("/api/v1/enrollments", json={"course_version_id": COURSE})
    assert response.status_code == 201
    return response.json()["id"]


def path(enrollment):
    return f"/api/v1/enrollments/{enrollment}/lessons/{LESSON}/progress"


def test_progress_survives_new_session_and_server_restart(setup):
    app, settings, engine = setup
    with TestClient(app) as first:
        original = sign_in(first)
        enrollment = enroll(first)
        assert enroll(first) == enrollment
        for _ in range(2):
            assert first.put(path(enrollment), json={"checkpoint_answer": "motor-driver"}).status_code == 200
        assert first.get("/api/v1/me").json()["progress"]["intro_completed"]
    # Same durable database, entirely new API and browser session.
    restarted = create_app(settings, engine=engine, provider=FakeIdentity())
    with TestClient(restarted) as second:
        restored = sign_in(second)
        assert restored["user"]["id"] == original["user"]["id"]
        assert restored["progress"]["intro_completed"]
    with app.state.session_factory() as db:
        assert db.scalar(select(func.count()).select_from(Enrollment)) == 1
        assert db.scalar(select(func.count()).select_from(LessonProgress)) == 1


def test_account_isolation_and_checkpoint_validation(setup):
    app, _, _ = setup
    with TestClient(app) as alice, TestClient(app) as bob:
        sign_in(alice)
        a = enroll(alice)
        assert alice.put(path(a), json={"checkpoint_answer": "controller"}).status_code == 422
        assert not alice.get("/api/v1/me").json()["progress"]["intro_completed"]
        sign_in(bob, "bob")
        assert bob.put(path(a), json={"checkpoint_answer": "motor-driver"}).status_code == 404
        assert bob.post("/api/v1/enrollments", json={"course_version_id": "unknown"}).status_code == 404
        assert alice.put(path(a), json={"checkpoint_answer": "motor-driver"}).status_code == 200
        assert not bob.get("/api/v1/me").json()["progress"]["intro_completed"]


def test_csrf_logout_and_expired_sessions(setup):
    app, settings, _ = setup
    with TestClient(app) as client:
        assert client.get("/api/v1/me").status_code == 401
        sign_in(client)
        cookie = client.cookies.get(settings.session_cookie)
        assert client.post("/api/v1/auth/logout", headers={"X-CSRF-Token": "wrong"}).status_code == 403
        assert client.post("/api/v1/auth/logout", headers={"Origin": "http://evil.test"}).status_code == 403
        assert client.post("/api/v1/auth/logout").status_code == 204
        client.cookies.set(settings.session_cookie, cookie)
        assert client.get("/api/v1/me").status_code == 401
        client.cookies.clear()
        sign_in(client)
        with app.state.session_factory() as db:
            db.execute(update(BrowserSession).values(expires_at=now() - 1))
            db.commit()
        assert client.get("/api/v1/me").status_code == 401


def test_disabled_account_and_cache_headers(setup):
    app, _, _ = setup
    with TestClient(app) as client:
        sign_in(client)
        response = client.get("/api/v1/me")
        assert response.headers["cache-control"] == "no-store"
        assert response.headers["access-control-allow-origin"] == "http://localhost:3000"
        with app.state.session_factory() as db:
            db.execute(update(User).values(active=False))
            db.commit()
        assert client.get("/api/v1/me").status_code == 401


def test_login_is_browser_bound_single_use_and_expires(setup):
    app, settings, _ = setup
    with TestClient(app) as initiator, TestClient(app) as other:
        start = initiator.get("/api/v1/auth/login", follow_redirects=False)
        state = parse_qs(urlsplit(start.headers["location"]).query)["state"][0]
        cookie = initiator.cookies.get(settings.login_cookie)
        params = {"state": state, "code": "alice"}
        wrong_browser = other.get("/api/v1/auth/callback", params=params, follow_redirects=False)
        assert "signin=failed" in wrong_browser.headers["location"]
        response = initiator.get("/api/v1/auth/callback", params=params, follow_redirects=False)
        assert response.headers["location"] == settings.frontend_url
        initiator.cookies.set(settings.login_cookie, cookie)
        replay = initiator.get("/api/v1/auth/callback", params=params, follow_redirects=False)
        assert "signin=failed" in replay.headers["location"]
        new_start = initiator.get("/api/v1/auth/login", follow_redirects=False)
        state = parse_qs(urlsplit(new_start.headers["location"]).query)["state"][0]
        with app.state.session_factory() as db:
            db.execute(update(LoginAttempt).values(expires_at=now() - 1))
            db.commit()
        expired = initiator.get("/api/v1/auth/callback", params={"state": state, "code": "alice"}, follow_redirects=False)
        assert "signin=failed" in expired.headers["location"]


def test_invalid_token_never_creates_a_session(setup):
    app, _, _ = setup
    with TestClient(app) as client:
        start = client.get("/api/v1/auth/login", follow_redirects=False)
        state = parse_qs(urlsplit(start.headers["location"]).query)["state"][0]
        failed = client.get("/api/v1/auth/callback", params={"state": state, "code": "invalid"}, follow_redirects=False)
        assert "signin=failed" in failed.headers["location"]
        assert client.get("/api/v1/me").status_code == 401


def test_production_requires_https():
    with pytest.raises(ValueError):
        Settings(development=False)
