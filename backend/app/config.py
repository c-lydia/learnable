from urllib.parse import urlsplit

from pydantic import model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="LEARNABLE_", env_file=".env", extra="ignore")

    database_url: str = "postgresql+psycopg://learnable:learnable-local-only@localhost:55432/learnable"
    frontend_url: str = "http://localhost:3000"
    api_url: str = "http://localhost:8000"
    oidc_issuer: str = "http://localhost:8081/realms/learnable"
    oidc_discovery_url: str = "http://localhost:8081/realms/learnable/.well-known/openid-configuration"
    oidc_client_id: str = "learnable-web"
    oidc_client_secret: str = "learnable-local-client-secret"
    development: bool = False
    session_seconds: int = 60 * 60 * 24 * 7

    @model_validator(mode="after")
    def validate_urls(self):
        for value in (self.frontend_url, self.api_url, self.oidc_issuer, self.oidc_discovery_url):
            url = urlsplit(value)
            if url.scheme not in ("http", "https") or not url.netloc or url.query or url.fragment:
                raise ValueError("Use absolute HTTP(S) URLs without query strings or fragments")
            if not self.development and url.scheme != "https":
                raise ValueError("HTTPS is required outside local development")
        if not self.development and self.oidc_client_secret == "learnable-local-client-secret":
            raise ValueError("Configure an OIDC client secret outside local development")
        if self.session_seconds <= 0:
            raise ValueError("Session lifetime must be positive")
        return self

    @property
    def frontend_origin(self):
        url = urlsplit(self.frontend_url)
        return f"{url.scheme}://{url.netloc}"

    @property
    def callback_url(self):
        return self.api_url.rstrip("/") + "/api/v1/auth/callback"

    @property
    def secure_cookies(self):
        return not self.development

    @property
    def session_cookie(self):
        return "learnable_session" if self.development else "__Host-learnable_session"

    @property
    def login_cookie(self):
        return "learnable_login" if self.development else "__Host-learnable_login"
