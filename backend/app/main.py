import hashlib
import logging
import secrets
import time
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI, HTTPException, Request, Response
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import RedirectResponse
from pydantic import BaseModel, ConfigDict
from sqlalchemy import create_engine, delete, select, text
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.dialects.sqlite import insert as sqlite_insert
from sqlalchemy.orm import Session, sessionmaker

from .config import Settings
from .identity import OidcProvider
from .models import BrowserSession, Enrollment, LessonProgress, LoginAttempt, User, new_id

COURSE = "motor-control-v1"
LESSON = "motor-intro-v1"
log = logging.getLogger(__name__)


def digest(value: str):
    return hashlib.sha256(value.encode()).hexdigest()


def now():
    return int(time.time())


class EnrollmentInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    course_version_id: str


class ProgressInput(BaseModel):
    model_config = ConfigDict(extra="forbid")
    checkpoint_answer: str


def create_app(settings=None, *, engine=None, provider=None):
    settings = settings or Settings()
    owns_engine = engine is None
    engine = engine or create_engine(settings.database_url, pool_pre_ping=True)
    factory = sessionmaker(engine, expire_on_commit=False)
    provider = provider or OidcProvider(settings)

    @asynccontextmanager
    async def lifespan(app):
        yield
        if owns_engine:
            engine.dispose()

    app = FastAPI(title="Learnable API", version="0.1.0", lifespan=lifespan)
    app.state.session_factory = factory
    app.add_middleware(
        CORSMiddleware,
        allow_origins=[settings.frontend_origin],
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT"],
        allow_headers=["Content-Type", "X-CSRF-Token"],
    )

    @app.middleware("http")
    async def private_responses(request, call_next):
        response = await call_next(request)
        response.headers["Cache-Control"] = "no-store"
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["Referrer-Policy"] = "no-referrer"
        return response

    def db_session():
        with factory() as db:
            yield db

    def principal(request: Request, db: Session = Depends(db_session)):
        token = request.cookies.get(settings.session_cookie, "")
        session = db.get(BrowserSession, digest(token)) if token else None
        user = db.get(User, session.user_id) if session else None
        if not session or session.expires_at <= now() or not user or not user.active:
            raise HTTPException(401, "Sign in to continue")
        if request.method not in ("GET", "HEAD", "OPTIONS"):
            if request.headers.get("origin") != settings.frontend_origin:
                raise HTTPException(403, "Request origin is not allowed")
            supplied = request.headers.get("x-csrf-token", "")
            if not secrets.compare_digest(supplied.encode(), session.csrf_token.encode()):
                raise HTTPException(403, "Invalid request token")
        return user, session

    def insert_for(model):
        # SQLite is used only by isolated API tests; local services use PostgreSQL.
        return (sqlite_insert if engine.dialect.name == "sqlite" else pg_insert)(model)

    def set_cookie(response, name, value, lifetime):
        response.set_cookie(
            name, value, max_age=lifetime, path="/", httponly=True,
            secure=settings.secure_cookies, samesite="lax",
        )

    def clear_cookie(response, name):
        response.delete_cookie(
            name, path="/", httponly=True, secure=settings.secure_cookies, samesite="lax"
        )

    def callback_failure():
        response = RedirectResponse(settings.frontend_url + "/?signin=failed", status_code=303)
        clear_cookie(response, settings.login_cookie)
        return response

    @app.get("/health")
    def health(db: Session = Depends(db_session)):
        db.execute(text("SELECT 1"))
        return {"status": "ok"}

    @app.get("/api/v1/auth/login")
    async def login(request: Request, db: Session = Depends(db_session)):
        state, browser, nonce, verifier = (secrets.token_urlsafe(32) for _ in range(4))
        try:
            url = await provider.authorization_url(state, nonce, verifier)
        except Exception as exc:
            log.warning("Identity provider unavailable: %s", type(exc).__name__)
            return callback_failure()
        db.execute(delete(LoginAttempt).where(LoginAttempt.expires_at <= now()))
        db.execute(delete(BrowserSession).where(BrowserSession.expires_at <= now()))
        old_browser = request.cookies.get(settings.login_cookie)
        if old_browser:
            db.execute(delete(LoginAttempt).where(LoginAttempt.browser_hash == digest(old_browser)))
        db.add(LoginAttempt(
            state_hash=digest(state), browser_hash=digest(browser), nonce=nonce,
            verifier=verifier, expires_at=now() + 600,
        ))
        db.commit()
        response = RedirectResponse(url, status_code=302)
        set_cookie(response, settings.login_cookie, browser, 600)
        return response

    @app.get("/api/v1/auth/callback")
    async def callback(request: Request, db: Session = Depends(db_session)):
        state = request.query_params.get("state", "")
        browser = request.cookies.get(settings.login_cookie, "")
        if not state or not browser:
            return callback_failure()
        # A single atomic delete consumes the browser-bound attempt exactly once.
        attempt = db.execute(delete(LoginAttempt).where(
            LoginAttempt.state_hash == digest(state),
            LoginAttempt.browser_hash == digest(browser),
            LoginAttempt.expires_at > now(),
        ).returning(LoginAttempt.nonce, LoginAttempt.verifier)).first()
        db.commit()
        code = request.query_params.get("code")
        if not attempt or not code or request.query_params.get("error"):
            return callback_failure()
        try:
            claims = await provider.exchange(code, attempt.nonce, attempt.verifier)
        except Exception as exc:
            log.warning("Identity verification failed: %s", type(exc).__name__)
            return callback_failure()
        subject = claims["sub"]
        display_name = str(claims.get("name") or claims.get("preferred_username") or "Traveler")[:255]
        db.execute(insert_for(User).values(
            id=new_id(), issuer=settings.oidc_issuer, subject=subject,
            display_name=display_name, active=True,
        ).on_conflict_do_nothing(index_elements=["issuer", "subject"]))
        user = db.scalar(select(User).where(User.issuer == settings.oidc_issuer, User.subject == subject))
        if not user.active:
            db.rollback()
            return callback_failure()
        user.display_name = display_name
        old_token = request.cookies.get(settings.session_cookie)
        if old_token:
            db.execute(delete(BrowserSession).where(BrowserSession.token_hash == digest(old_token)))
        token = secrets.token_urlsafe(32)
        db.add(BrowserSession(
            token_hash=digest(token), user_id=user.id, csrf_token=secrets.token_urlsafe(32),
            expires_at=now() + settings.session_seconds,
        ))
        db.commit()
        response = RedirectResponse(settings.frontend_url, status_code=303)
        clear_cookie(response, settings.login_cookie)
        set_cookie(response, settings.session_cookie, token, settings.session_seconds)
        return response

    @app.get("/api/v1/me")
    def me(auth=Depends(principal), db: Session = Depends(db_session)):
        user, session = auth
        completed = db.scalar(select(LessonProgress).join(Enrollment).where(
            Enrollment.user_id == user.id, Enrollment.course_version_id == COURSE,
            LessonProgress.lesson_version_id == LESSON,
        ))
        return {
            "user": {"id": user.id, "display_name": user.display_name},
            "csrf_token": session.csrf_token,
            "progress": {"course_version_id": COURSE, "lesson_version_id": LESSON,
                         "intro_completed": completed is not None},
        }

    @app.post("/api/v1/auth/logout", status_code=204)
    def logout(auth=Depends(principal), db: Session = Depends(db_session)):
        db.delete(auth[1])
        db.commit()
        response = Response(status_code=204)
        clear_cookie(response, settings.session_cookie)
        clear_cookie(response, settings.login_cookie)
        return response

    @app.post("/api/v1/enrollments", status_code=201)
    def enroll(body: EnrollmentInput, auth=Depends(principal), db: Session = Depends(db_session)):
        if body.course_version_id != COURSE:
            raise HTTPException(404, "Course version is not available")
        db.execute(insert_for(Enrollment).values(
            id=new_id(), user_id=auth[0].id, course_version_id=COURSE,
        ).on_conflict_do_nothing(index_elements=["user_id", "course_version_id"]))
        enrollment = db.scalar(select(Enrollment).where(
            Enrollment.user_id == auth[0].id, Enrollment.course_version_id == COURSE,
        ))
        db.commit()
        return {"id": enrollment.id, "course_version_id": COURSE}

    @app.put("/api/v1/enrollments/{enrollment_id}/lessons/{lesson_id}/progress")
    def save_progress(enrollment_id: str, lesson_id: str, body: ProgressInput,
                      auth=Depends(principal), db: Session = Depends(db_session)):
        enrollment = db.scalar(select(Enrollment).where(
            Enrollment.id == enrollment_id, Enrollment.user_id == auth[0].id,
            Enrollment.course_version_id == COURSE,
        ))
        if not enrollment or lesson_id != LESSON:
            raise HTTPException(404, "Lesson enrollment is not available")
        if body.checkpoint_answer != "motor-driver":
            raise HTTPException(422, "Complete the introduction checkpoint first")
        db.execute(insert_for(LessonProgress).values(
            enrollment_id=enrollment.id, lesson_version_id=LESSON, completed_at=now(),
        ).on_conflict_do_nothing(index_elements=["enrollment_id", "lesson_version_id"]))
        db.commit()
        return {"lesson_version_id": LESSON, "intro_completed": True, "kind": "practice"}

    return app
