from functools import lru_cache
from pydantic import Field, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_env: str = "development"
    api_v1_prefix: str = "/api/v1"
    database_url: str = "sqlite:///./khazaen-dev.db"
    jwt_secret_key: str = "development-only-secret-change-before-deploy-000000000000"
    jwt_issuer: str = "khazaen-al-huda-api"
    jwt_audience: str = "khazaen-al-huda-mobile"
    access_token_minutes: int = Field(default=15, ge=5, le=60)
    refresh_token_days: int = Field(default=30, ge=1, le=90)
    cors_origins: str = "http://localhost:3000"
    trusted_hosts: str = "localhost,127.0.0.1"
    trusted_proxy_cidrs: str = ""

    email_verification_required: bool = False
    smtp_host: str | None = None
    smtp_port: int = Field(default=587, ge=1, le=65535)
    smtp_username: str | None = None
    smtp_password: str | None = None
    email_from_address: str | None = None
    smtp_starttls: bool = True
    verification_token_minutes: int = Field(default=30, ge=5, le=1440)
    password_reset_token_minutes: int = Field(default=20, ge=5, le=120)

    rate_limit_enabled: bool = True
    rate_limit_hmac_secret: str = "development-rate-limit-secret-change-before-deploy-000000000000"

    @model_validator(mode="after")
    def validate_production_security(self):
        if self.app_env.lower() == "production":
            if len(self.jwt_secret_key.encode("utf-8")) < 32:
                raise ValueError("JWT_SECRET_KEY must contain at least 32 bytes in production")
            if self.jwt_secret_key.startswith("development-only") or "CHANGE_ME" in self.jwt_secret_key:
                raise ValueError("A unique JWT_SECRET_KEY is required in production")
            if self.database_url.startswith("sqlite"):
                raise ValueError("SQLite is not supported for production deployment")
            origins = self.cors_origin_list
            hosts = self.trusted_host_list
            if not origins or any(not origin.startswith("https://") for origin in origins):
                raise ValueError("Production CORS origins must be explicit HTTPS origins")
            if not hosts or "*" in hosts:
                raise ValueError("Production TRUSTED_HOSTS must contain explicit hostnames")
            if not self.trusted_proxy_cidr_list:
                raise ValueError("TRUSTED_PROXY_CIDRS must identify the controlled reverse proxy in production")
            if not self.rate_limit_enabled:
                raise ValueError("RATE_LIMIT_ENABLED must remain enabled in production")
            if not self.jwt_issuer.strip() or not self.jwt_audience.strip():
                raise ValueError("JWT issuer and audience are required in production")
            if not self.email_verification_required:
                raise ValueError("EMAIL_VERIFICATION_REQUIRED must be enabled in production")
            if not self.smtp_host or not self.email_from_address:
                raise ValueError("SMTP_HOST and EMAIL_FROM_ADDRESS are required in production")
            if not self.smtp_starttls:
                raise ValueError("SMTP_STARTTLS must be enabled in production")
            if bool(self.smtp_username) != bool(self.smtp_password):
                raise ValueError("SMTP_USERNAME and SMTP_PASSWORD must be configured together")
            if len(self.rate_limit_hmac_secret.encode("utf-8")) < 32 or "CHANGE_ME" in self.rate_limit_hmac_secret or self.rate_limit_hmac_secret.startswith("development"):
                raise ValueError("A unique RATE_LIMIT_HMAC_SECRET is required in production")
        if not self.api_v1_prefix.startswith("/") or self.api_v1_prefix.endswith("/"):
            raise ValueError("API_V1_PREFIX must start with / and must not end with /")
        # Fail configuration early if an invalid proxy range is supplied.
        import ipaddress
        for cidr in self.trusted_proxy_cidr_list:
            try:
                ipaddress.ip_network(cidr, strict=False)
            except ValueError as exc:
                raise ValueError(f"Invalid TRUSTED_PROXY_CIDRS entry: {cidr}") from exc
        return self

    @property
    def trusted_proxy_cidr_list(self) -> list[str]:
        return [item.strip() for item in self.trusted_proxy_cidrs.split(",") if item.strip()]

    @property
    def cors_origin_list(self) -> list[str]:
        return [item.strip() for item in self.cors_origins.split(",") if item.strip()]

    @property
    def trusted_host_list(self) -> list[str]:
        return [item.strip() for item in self.trusted_hosts.split(",") if item.strip()]


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    return Settings()
