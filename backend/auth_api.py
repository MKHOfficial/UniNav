from __future__ import annotations

from contextlib import contextmanager
from datetime import datetime, timedelta, timezone
from functools import lru_cache
import hashlib
import os
import re
import secrets
from typing import Generator

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerifyMismatchError
from fastapi import APIRouter, Header, HTTPException
from google.auth.exceptions import GoogleAuthError
from google.auth.transport.requests import Request as GoogleAuthRequest
from google.oauth2 import id_token
from pydantic import BaseModel, ConfigDict, Field, field_validator
from pymongo import MongoClient, ReturnDocument
from pymongo.database import Database
from pymongo.errors import DuplicateKeyError, PyMongoError

router = APIRouter(prefix="/api/auth", tags=["authentication"])

_TOKEN_LIFETIME = timedelta(days=7)
_PASSWORD_HASHER = PasswordHasher()
_DEFAULT_GOOGLE_CLIENT_ID = (
    "816710765050-gap19uo0iuldo3hh7pjkv6ni2kr05lv1.apps.googleusercontent.com"
)
_EMAIL_PATTERN = re.compile(
    r"^[A-Z0-9.!#$%&'*+/=?^_`{|}~-]+@(?:gmail\.com|uog\.edu\.pk)$",
    re.IGNORECASE,
)


class RegisterRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    name: str = Field(max_length=80)
    phone_number: str
    email: str
    password: str = Field(min_length=8, max_length=128)
    google_id_token: str = Field(min_length=100, max_length=8192)

    @field_validator("email")
    @classmethod
    def validate_email(cls, value: str) -> str:
        return normalize_email(value)

    @field_validator("name")
    @classmethod
    def validate_name(cls, value: str) -> str:
        name = value.strip()
        if not 2 <= len(name) <= 80:
            raise ValueError("Name must contain 2 to 80 characters.")
        return name

    @field_validator("phone_number")
    @classmethod
    def validate_phone_number(cls, value: str) -> str:
        return normalize_phone_number(value)


class LoginRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    email: str
    password: str = Field(min_length=1, max_length=128)

    @field_validator("email")
    @classmethod
    def validate_email(cls, value: str) -> str:
        return normalize_email(value)


class GoogleLoginRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    google_id_token: str = Field(min_length=100, max_length=8192)


def normalize_phone_number(value: str) -> str:
    phone = re.sub(r"[\s().-]", "", value)
    if phone.startswith("00"):
        phone = f"+{phone[2:]}"
    if re.fullmatch(r"03\d{9}", phone):
        phone = f"+92{phone[1:]}"
    if not re.fullmatch(r"\+923\d{9}", phone):
        raise ValueError(
            "Enter a Pakistani mobile number, such as 03XXXXXXXXX or +923XXXXXXXXX."
        )
    return phone


def normalize_email(value: str) -> str:
    email = value.strip().casefold()
    if (
        len(email) > 254
        or not _EMAIL_PATTERN.fullmatch(email)
        or len(email.partition("@")[0]) > 64
        or email.partition("@")[0].startswith(".")
        or email.partition("@")[0].endswith(".")
        or ".." in email.partition("@")[0]
    ):
        raise ValueError("Enter a valid Gmail or @uog.edu.pk address.")
    return email


def _google_client_id() -> str:
    return os.environ.get(
        "UNINAV_GOOGLE_CLIENT_ID",
        _DEFAULT_GOOGLE_CLIENT_ID,
    ).strip()


def _verify_google_identity(token: str) -> dict[str, str]:
    client_id = _google_client_id()
    if not client_id:
        raise HTTPException(
            status_code=503,
            detail="Google Sign-In is not configured on the backend.",
        )
    try:
        claims = id_token.verify_oauth2_token(
            token,
            GoogleAuthRequest(),
            audience=client_id,
        )
    except ValueError as error:
        raise HTTPException(
            status_code=401,
            detail="The Google sign-in token is invalid or expired.",
        ) from error
    except GoogleAuthError as error:
        raise HTTPException(
            status_code=503,
            detail="Google identity verification is temporarily unavailable.",
        ) from error

    try:
        email = normalize_email(str(claims.get("email", "")))
    except ValueError as error:
        raise HTTPException(
            status_code=403,
            detail="Use a verified Gmail or @uog.edu.pk account to continue.",
        ) from error
    subject = claims.get("sub")
    if claims.get("email_verified") is not True or not isinstance(subject, str):
        raise HTTPException(
            status_code=401,
            detail="Google did not verify ownership of this email address.",
        )
    return {
        "email": email,
        "subject": subject,
        "name": str(claims.get("name") or ""),
    }


@lru_cache(maxsize=4)
def _mongo_client(uri: str) -> MongoClient:
    return MongoClient(uri, serverSelectionTimeoutMS=3000, tz_aware=True)


@contextmanager
def _database() -> Generator[Database, None, None]:
    uri = os.environ.get("UNINAV_MONGODB_URI", "mongodb://127.0.0.1:27017")
    database_name = os.environ.get("UNINAV_MONGODB_DATABASE", "uninav").strip()
    if not database_name:
        raise HTTPException(
            status_code=503,
            detail="UNINAV_MONGODB_DATABASE must not be empty.",
        )
    try:
        client = _mongo_client(uri)
        database = client[database_name]
        client.admin.command("ping")
        phone_index = database.users.index_information().get("phone_number_1")
        if phone_index is not None and not phone_index.get("sparse", False):
            database.users.drop_index("phone_number_1")
        database.users.create_index("phone_number", unique=True, sparse=True)
        database.users.create_index("email", unique=True)
        database.users.create_index("google_sub", unique=True, sparse=True)
        database.auth_sessions.create_index("user_id")
        database.auth_sessions.create_index("expires_at", expireAfterSeconds=0)
        yield database
    except PyMongoError as error:
        raise HTTPException(
            status_code=503,
            detail=(
                "MongoDB is unavailable. Start the local MongoDB service and "
                "check UNINAV_MONGODB_URI."
            ),
        ) from error


def _utc_now() -> datetime:
    return datetime.now(timezone.utc)


def _isoformat(value: datetime) -> str:
    return value.isoformat(timespec="seconds")


def _public_user(row: dict) -> dict:
    return {
        "id": row["_id"],
        "name": row["name"],
        "phone_number": row.get("phone_number"),
        "email": row["email"],
        "created_at": _isoformat(row["created_at"]),
        "phone_verified": False,
        "email_verified": bool(row["email_verified"]),
        "email_format_validated": bool(
            row.get("email_format_validated", row["email_verified"])
        ),
        "university_verified": False,
    }


def _issue_session(
    database: Database,
    user_id: int,
    user: dict,
) -> dict:
    now = _utc_now()
    expires_at = now + _TOKEN_LIFETIME
    token = secrets.token_urlsafe(32)
    token_hash = hashlib.sha256(token.encode("utf-8")).hexdigest()
    database.auth_sessions.delete_many({"expires_at": {"$lte": now}})
    database.auth_sessions.insert_one(
        {
            "_id": token_hash,
            "user_id": user_id,
            "created_at": now,
            "expires_at": expires_at,
        }
    )
    return {
        "access_token": token,
        "token_type": "bearer",
        "expires_at": _isoformat(expires_at),
        "user": _public_user(user),
    }


def _invalid_credentials() -> HTTPException:
    return HTTPException(
        status_code=401,
        detail="Email or password is incorrect.",
        headers={"WWW-Authenticate": "Bearer"},
    )


def _bearer_token(authorization: str | None) -> str:
    if authorization is None:
        raise HTTPException(
            status_code=401,
            detail="Sign in to continue.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    scheme, separator, token = authorization.partition(" ")
    if not separator or scheme.casefold() != "bearer" or not token.strip():
        raise HTTPException(
            status_code=401,
            detail="A valid bearer token is required.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return token.strip()


@router.get("/config")
def auth_config() -> dict:
    return {
        "registration_enabled": True,
        "login_enabled": True,
        "database": "MongoDB",
        "database_name": os.environ.get("UNINAV_MONGODB_DATABASE", "uninav"),
        "phone_verification_enabled": False,
        "email_verification_enabled": False,
        "email_format_validation_enabled": True,
        "google_signin_enabled": bool(_google_client_id()),
        "university_verification_enabled": False,
    }


@router.post("/register", status_code=201)
def register(request: RegisterRequest) -> dict:
    identity = _verify_google_identity(request.google_id_token)
    if identity["email"] != request.email:
        raise HTTPException(
            status_code=403,
            detail="The Google account must match the email address on the form.",
        )
    with _database() as database:
        existing_user = database.users.find_one(
            {
                "$or": [
                    {"email": request.email},
                    {"phone_number": request.phone_number},
                ]
            },
            {"_id": 1},
        )
        if existing_user is not None:
            raise HTTPException(
                status_code=409,
                detail="An account with this email or phone number already exists.",
            )
        sequence = database.counters.find_one_and_update(
            {"_id": "users"},
            {"$inc": {"sequence": 1}},
            upsert=True,
            return_document=ReturnDocument.AFTER,
        )
        user_id = sequence["sequence"]
        now = _utc_now()
        user = {
            "_id": user_id,
            "name": request.name,
            "phone_number": request.phone_number,
            "email": request.email,
            "email_verified": True,
            "email_format_validated": True,
            "google_sub": identity["subject"],
            "password_hash": _PASSWORD_HASHER.hash(request.password),
            "created_at": now,
        }
        try:
            database.users.insert_one(user)
        except DuplicateKeyError as error:
            raise HTTPException(
                status_code=409,
                detail="An account with this email or phone number already exists.",
            ) from error
        return _issue_session(database, user_id, user)


@router.post("/google")
def google_login(request: GoogleLoginRequest) -> dict:
    identity = _verify_google_identity(request.google_id_token)
    with _database() as database:
        user = database.users.find_one({"google_sub": identity["subject"]})
        if user is None:
            user = database.users.find_one({"email": identity["email"]})
        if user is None:
            user = {
                "_id": database.counters.find_one_and_update(
                    {"_id": "users"},
                    {"$inc": {"sequence": 1}},
                    upsert=True,
                    return_document=ReturnDocument.AFTER,
                )["sequence"],
                "name": identity["name"].strip() or identity["email"].partition("@")[0],
                "email": identity["email"],
                "email_verified": True,
                "email_format_validated": True,
                "google_sub": identity["subject"],
                "created_at": _utc_now(),
            }
            try:
                database.users.insert_one(user)
            except DuplicateKeyError:
                user = database.users.find_one(
                    {"google_sub": identity["subject"]}
                )
                if user is None:
                    user = database.users.find_one({"email": identity["email"]})
                if user is None:
                    raise HTTPException(
                        status_code=409,
                        detail="This Google account could not be linked to a UniNav account.",
                    )
        if (
            user["email"] != identity["email"]
            or user.get("google_sub") not in (None, identity["subject"])
        ):
            raise HTTPException(
                status_code=409,
                detail="This Google account is linked to a different UniNav account.",
            )
        try:
            database.users.update_one(
                {"_id": user["_id"]},
                {
                    "$set": {
                        "google_sub": identity["subject"],
                        "email_verified": True,
                        "email_format_validated": True,
                    }
                },
            )
        except DuplicateKeyError as error:
            raise HTTPException(
                status_code=409,
                detail="This Google account is linked to a different UniNav account.",
            ) from error
        user["google_sub"] = identity["subject"]
        user["email_verified"] = True
        user["email_format_validated"] = True
        return _issue_session(database, user["_id"], user)


@router.post("/login")
def login(request: LoginRequest) -> dict:
    with _database() as database:
        user = database.users.find_one({"email": request.email})
        if user is None:
            raise _invalid_credentials()
        password_hash = user.get("password_hash")
        if password_hash is None:
            password_matches = False
        else:
            try:
                password_matches = _PASSWORD_HASHER.verify(
                    password_hash,
                    request.password,
                )
            except (InvalidHashError, VerifyMismatchError):
                password_matches = False
        if not password_matches:
            raise _invalid_credentials()
        return _issue_session(database, user["_id"], user)


@router.get("/me")
def current_user(authorization: str | None = Header(default=None)) -> dict:
    token = _bearer_token(authorization)
    token_hash = hashlib.sha256(token.encode("utf-8")).hexdigest()
    now = _utc_now()
    with _database() as database:
        session = database.auth_sessions.find_one(
            {"_id": token_hash, "expires_at": {"$gt": now}}
        )
        user = (
            database.users.find_one({"_id": session["user_id"]})
            if session is not None
            else None
        )
    if user is None:
        raise HTTPException(
            status_code=401,
            detail="Your session is invalid or has expired. Sign in again.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return _public_user(user)


@router.post("/logout")
def logout(authorization: str | None = Header(default=None)) -> dict:
    token = _bearer_token(authorization)
    token_hash = hashlib.sha256(token.encode("utf-8")).hexdigest()
    with _database() as database:
        result = database.auth_sessions.delete_one({"_id": token_hash})
    if result.deleted_count == 0:
        raise HTTPException(
            status_code=401,
            detail="Your session is invalid or has expired.",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return {"status": "signed_out"}
