from __future__ import annotations

from datetime import datetime
from enum import Enum
from typing import Any
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator, model_validator


class StrictModel(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class RegisterRequest(StrictModel):
    email: str = Field(min_length=6, max_length=254)
    password: str = Field(min_length=10, max_length=128)

    @field_validator("email")
    @classmethod
    def validate_email(cls, value: str) -> str:
        value = value.strip().lower()
        if value.count("@") != 1:
            raise ValueError("A valid email address is required")
        local, domain = value.split("@", 1)
        if not local or not domain or "." not in domain or any(ch.isspace() for ch in value):
            raise ValueError("A valid email address is required")
        if len(value) > 254:
            raise ValueError("Email address is too long")
        return value


class LoginRequest(RegisterRequest):
    pass


class RefreshRequest(StrictModel):
    refresh_token: str = Field(min_length=40, max_length=180)


class TokenResponse(StrictModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int
    user_id: str
    email: str
    role: str = "user"
    email_verified: bool = False


class UserResponse(StrictModel):
    id: str
    email: str
    role: str
    email_verified: bool
    created_at: datetime


class EmailTokenRequest(StrictModel):
    token: str = Field(min_length=32, max_length=180)


class EmailRequest(StrictModel):
    email: str = Field(min_length=6, max_length=254)

    @field_validator("email")
    @classmethod
    def normalize_email(cls, value: str) -> str:
        value = value.strip().lower()
        if value.count("@") != 1 or "." not in value.rsplit("@", 1)[-1]:
            raise ValueError("A valid email address is required")
        return value


class PasswordResetRequest(StrictModel):
    token: str = Field(min_length=32, max_length=180)
    new_password: str = Field(min_length=10, max_length=128)


class AccountDeletionRequest(StrictModel):
    password: str = Field(min_length=1, max_length=128)
    confirmation: str = Field(min_length=1, max_length=40)


class AccountExportResponse(StrictModel):
    exported_at: datetime
    format_version: int
    account: dict[str, Any]
    synchronized_data: dict[str, list[dict[str, Any]]]


class UserRole(str, Enum):
    user = "user"
    editor = "editor"
    admin = "admin"


class RoleUpdateRequest(StrictModel):
    role: UserRole


class AdminUserResponse(StrictModel):
    id: str
    email: str
    role: UserRole
    is_active: bool
    email_verified: bool
    created_at: datetime


class EditorialStatus(str, Enum):
    draft = "draft"
    in_review = "in_review"
    approved = "approved"
    rejected = "rejected"
    withdrawn = "withdrawn"


class EditorialType(str, Enum):
    quran = "quran"
    dua = "dua"
    ziyarat = "ziyarat"
    library = "library"
    audio = "audio"
    tasbih = "tasbih"
    article = "article"


class EditorialCreateRequest(StrictModel):
    content_type: EditorialType
    content_key: str = Field(min_length=1, max_length=180)
    title: str = Field(min_length=1, max_length=300)
    body: str = Field(min_length=1, max_length=500_000)
    source_metadata: dict[str, Any] = Field(default_factory=dict)

    @field_validator("content_key", "title", "body")
    @classmethod
    def nonblank(cls, value: str) -> str:
        if not value.strip():
            raise ValueError("Value must not be blank")
        return value.strip()


class EditorialUpdateRequest(StrictModel):
    expected_version: int = Field(ge=1)
    title: str | None = Field(default=None, min_length=1, max_length=300)
    body: str | None = Field(default=None, min_length=1, max_length=500_000)
    source_metadata: dict[str, Any] | None = None

    @model_validator(mode="after")
    def require_update(self):
        if self.title is None and self.body is None and self.source_metadata is None:
            raise ValueError("At least one field must be updated")
        if self.title is not None and not self.title.strip():
            raise ValueError("Title must not be blank")
        if self.body is not None and not self.body.strip():
            raise ValueError("Body must not be blank")
        return self


class EditorialRejectRequest(StrictModel):
    reason: str = Field(min_length=5, max_length=1000)


class EditorialContentResponse(StrictModel):
    id: str
    content_type: str
    content_key: str
    title: str
    body: str
    source_metadata: dict[str, Any]
    status: str
    version: int
    created_by: str | None
    updated_by: str | None
    reviewed_by: str | None
    rejection_reason: str | None
    created_at: datetime
    updated_at: datetime
    published_at: datetime | None


class PublicEditorialContentResponse(StrictModel):
    id: str
    content_type: str
    content_key: str
    title: str
    body: str
    source_metadata: dict[str, Any]
    content_metadata: dict[str, Any] = Field(default_factory=dict)
    version: int
    published_at: datetime | None


class EditorialDeliveryChange(StrictModel):
    cursor: int
    content_id: str
    content_type: str
    content_key: str
    action: str
    version: int
    payload: dict[str, Any] | None
    sha256: str
    created_at: datetime


class EditorialDeliveryPage(StrictModel):
    changes: list[EditorialDeliveryChange]
    next_cursor: int
    server_cursor: int
    has_more: bool


class EditorialDeliveryStatus(StrictModel):
    server_cursor: int
    page_limit: int = 5
    supported_content_types: list[str]


class EditorialAuditResponse(StrictModel):
    id: str
    content_id: str
    actor_user_id: str
    action: str
    from_status: str | None
    to_status: str | None
    note: str | None
    created_at: datetime


class SyncAction(str, Enum):
    upsert = "upsert"
    delete = "delete"


class SyncOperationInput(StrictModel):
    operation_id: UUID
    entity_type: str = Field(min_length=1, max_length=40)
    record_id: str = Field(min_length=1, max_length=160)
    action: SyncAction
    base_version: int = Field(ge=0)
    payload: dict[str, Any] | None = None

    @model_validator(mode="after")
    def validate_action_payload(self):
        if self.action == SyncAction.upsert and self.payload is None:
            raise ValueError("Upsert operations require a payload")
        if self.action == SyncAction.delete and self.payload is not None:
            raise ValueError("Delete operations must not include a payload")
        return self


class SyncPushRequest(StrictModel):
    operations: list[SyncOperationInput] = Field(min_length=1, max_length=100)

    @model_validator(mode="after")
    def unique_operations(self):
        operation_ids = [str(item.operation_id) for item in self.operations]
        record_keys = [(item.entity_type, item.record_id) for item in self.operations]
        if len(operation_ids) != len(set(operation_ids)):
            raise ValueError("Duplicate operation_id in batch")
        if len(record_keys) != len(set(record_keys)):
            raise ValueError("A batch may contain only one operation per record")
        return self


class PushResult(StrictModel):
    operation_id: str
    status: str
    version: int
    cursor: int | None = None
    server_payload: dict[str, Any] | None = None
    server_deleted: bool = False


class SyncPushResponse(StrictModel):
    results: list[PushResult]
    server_cursor: int


class SyncChangeResponse(StrictModel):
    cursor: int
    entity_type: str
    record_id: str
    action: str
    payload: dict[str, Any] | None
    version: int
    created_at: datetime


class SyncPullResponse(StrictModel):
    changes: list[SyncChangeResponse]
    next_cursor: int
    server_cursor: int
    has_more: bool


class SyncStatusResponse(StrictModel):
    server_cursor: int
    active_sessions: int
