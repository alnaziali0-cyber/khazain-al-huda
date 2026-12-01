from contextlib import asynccontextmanager
import ipaddress
from uuid import uuid4

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text
from sqlalchemy.engine import Engine
from starlette.middleware.trustedhost import TrustedHostMiddleware

from app.auth import router as auth_router
from app.account import router as account_router
from app.admin import admin_router, editorial_router
from app.config import Settings, get_settings
from app.database import engine as default_engine
from app.dependencies import get_db
from app.sync import router as sync_router
from app.rate_limits import consume_rate_limit
from fastapi.responses import JSONResponse


def _rate_limit_client_identity(request: Request, config: Settings) -> str:
    """Resolve a client IP without trusting spoofable forwarding headers.

    Forwarded addresses are considered only when the immediate TCP peer belongs
    to TRUSTED_PROXY_CIDRS. Reverse proxies must append/overwrite X-Forwarded-For
    correctly; see backend/README.md for the required deployment contract.
    """
    peer = request.client.host if request.client is not None else "unknown"
    try:
        peer_ip = ipaddress.ip_address(peer)
    except ValueError:
        return peer

    trusted_networks = [
        ipaddress.ip_network(value, strict=False)
        for value in config.trusted_proxy_cidr_list
    ]
    if not any(peer_ip in network for network in trusted_networks):
        return str(peer_ip)

    forwarded = request.headers.get("x-forwarded-for", "")
    chain: list[ipaddress.IPv4Address | ipaddress.IPv6Address] = []
    for value in forwarded.split(","):
        candidate = value.strip()
        if not candidate:
            continue
        try:
            chain.append(ipaddress.ip_address(candidate))
        except ValueError:
            # Ignore malformed intermediary entries rather than accepting raw text
            # as an identity key.
            continue

    for candidate_ip in reversed(chain):
        if any(candidate_ip in network for network in trusted_networks):
            continue
        return str(candidate_ip)
    return str(peer_ip)


def create_app(
    settings_override: Settings | None = None,
    engine_override: Engine | None = None,
) -> FastAPI:
    config = settings_override or get_settings()
    db_engine = engine_override or default_engine

    @asynccontextmanager
    async def lifespan(app: FastAPI):
        # Production schema is managed by Alembic before Uvicorn starts.
        yield

    application = FastAPI(
        title="Khazaen Al-Huda API",
        version="1.2.0",
        description="Khazaen account, synchronization, and approved editorial content-delivery API.",
        docs_url=None if config.app_env == "production" else "/docs",
        redoc_url=None if config.app_env == "production" else "/redoc",
        openapi_url=None if config.app_env == "production" else "/openapi.json",
        lifespan=lifespan,
    )

    application.state.db_engine = db_engine

    if config.trusted_host_list and config.trusted_host_list != ["*"]:
        application.add_middleware(TrustedHostMiddleware, allowed_hosts=config.trusted_host_list)

    application.add_middleware(
        CORSMiddleware,
        allow_origins=config.cors_origin_list,
        allow_credentials=False,
        allow_methods=["GET", "POST", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "X-Request-ID"],
        max_age=600,
    )

    @application.middleware("http")
    async def authentication_rate_limit(request: Request, call_next):
        if not request.url.path.startswith(f"{config.api_v1_prefix}/auth/"):
            return await call_next(request)
        path = request.url.path.rsplit("/", 1)[-1]
        limits = {
            "login": (8, 900),
            "register": (5, 3600),
            "refresh": (30, 60),
            "verify-email": (10, 3600),
            "resend-verification": (5, 3600),
            "forgot-password": (5, 3600),
            "reset-password": (8, 3600),
        }
        rule = limits.get(path)
        if rule is None or request.method != "POST":
            return await call_next(request)
        client_ip = _rate_limit_client_identity(request, config)
        allowed, retry_after = consume_rate_limit(
            db_engine, config, client_ip, path, limit=rule[0], window_seconds=rule[1]
        )
        if not allowed:
            response = JSONResponse(
                status_code=429,
                content={"detail": "Too many requests. Please try again later."},
                headers={"Retry-After": str(retry_after), "Cache-Control": "no-store"},
            )
            return response
        return await call_next(request)

    @application.middleware("http")
    async def security_headers(request: Request, call_next):
        request_id = request.headers.get("X-Request-ID", "")[:80] or str(uuid4())
        response = await call_next(request)
        response.headers["X-Request-ID"] = request_id
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "no-referrer"
        response.headers["Cache-Control"] = "no-store"
        response.headers["Pragma"] = "no-cache"
        if request.url.scheme == "https":
            response.headers["Strict-Transport-Security"] = "max-age=31536000; includeSubDomains"
        return response

    @application.get("/health/live", tags=["health"])
    def live():
        return {"status": "alive"}

    @application.get("/health/ready", tags=["health"])
    def ready():
        with db_engine.connect() as connection:
            connection.execute(text("SELECT 1"))
        return {"status": "ready", "database": "reachable"}

    if settings_override is not None:
        application.dependency_overrides[get_settings] = lambda: config
    if engine_override is not None:
        from sqlalchemy.orm import sessionmaker

        test_session_factory = sessionmaker(bind=db_engine, autoflush=False, expire_on_commit=False)

        def override_get_db():
            db = test_session_factory()
            try:
                yield db
            except Exception:
                db.rollback()
                raise
            finally:
                db.close()

        application.dependency_overrides[get_db] = override_get_db

    application.include_router(auth_router, prefix=config.api_v1_prefix)
    application.include_router(account_router, prefix=config.api_v1_prefix)
    application.include_router(admin_router, prefix=config.api_v1_prefix)
    application.include_router(editorial_router, prefix=config.api_v1_prefix)
    application.include_router(sync_router, prefix=config.api_v1_prefix)
    return application


app = create_app()
