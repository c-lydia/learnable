from authlib.integrations.starlette_client import OAuth

from .config import Settings


class OidcProvider:
    def __init__(self, settings: Settings):
        self.settings = settings
        self.client = OAuth().register(
            "identity",
            client_id=settings.oidc_client_id,
            client_secret=settings.oidc_client_secret,
            server_metadata_url=settings.oidc_discovery_url,
            client_kwargs={
                "scope": "openid profile",
                "code_challenge_method": "S256",
                "timeout": 10,
            },
        )

    async def check_metadata(self):
        metadata = await self.client.load_server_metadata()
        if metadata.get("issuer") != self.settings.oidc_issuer:
            raise ValueError("Unexpected identity issuer")
        # Only asymmetric signatures from the configured provider are accepted.
        metadata["id_token_signing_alg_values_supported"] = ["RS256"]

    async def authorization_url(self, state: str, nonce: str, verifier: str):
        await self.check_metadata()
        result = await self.client.create_authorization_url(
            self.settings.callback_url,
            state=state,
            nonce=nonce,
            code_verifier=verifier,
            prompt="login",
        )
        return result["url"]

    async def exchange(self, code: str, nonce: str, verifier: str):
        await self.check_metadata()
        token = await self.client.fetch_access_token(
            redirect_uri=self.settings.callback_url, code=code, code_verifier=verifier
        )
        claims = await self.client.parse_id_token(
            token,
            nonce=nonce,
            leeway=30,
            claims_options={
                "iss": {"essential": True, "value": self.settings.oidc_issuer},
                "aud": {"essential": True, "value": self.settings.oidc_client_id},
                "sub": {"essential": True},
                "exp": {"essential": True},
                "iat": {"essential": True},
                "nonce": {"essential": True, "value": nonce},
            },
        )
        if not claims or not claims.get("sub"):
            raise ValueError("Missing verified identity")
        # No provider tokens are exposed to Flutter or retained in a browser cookie.
        return dict(claims)
