from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, ConfigDict

router = APIRouter(
    prefix="/api/university/v1",
    tags=["university-integration"],
)

_INTEGRATION_MESSAGE = (
    "University of Gujrat APIs have not been provided or configured. "
    "These routes are UniNav placeholders, not official UOG endpoints."
)


class LoginInitiationRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")


def _not_configured(service: str) -> None:
    raise HTTPException(
        status_code=503,
        detail={
            "code": "university_integration_not_configured",
            "service": service,
            "message": _INTEGRATION_MESSAGE,
        },
    )


@router.get("/integration")
def integration_status() -> dict:
    return {
        "provider": "University of Gujrat",
        "mode": "placeholder",
        "configured": False,
        "is_demo_data": True,
        "message": _INTEGRATION_MESSAGE,
        "endpoints": {
            "campuses": "/api/university/v1/campuses",
            "auth_config": "/api/university/v1/auth/config",
            "login": "/api/university/v1/auth/login",
            "auth_callback": "/api/university/v1/auth/callback",
            "student_profile": "/api/university/v1/student/profile",
            "directory": "/api/university/v1/directory",
        },
    }


@router.get("/campuses")
def university_campuses() -> dict:
    return {
        "provider": "mock",
        "is_demo_data": True,
        "campuses": [
            {
                "id": "hafiz-hayat",
                "name": "Hafiz Hayat Campus",
                "university": "University of Gujrat",
            }
        ],
        "message": "Demo campus record; replace with the official UOG API.",
    }


@router.get("/auth/config")
def auth_config() -> dict:
    return {
        "provider": "University of Gujrat",
        "mode": "placeholder",
        "login_enabled": False,
        "credentials_handled_by_university": True,
        "message": _INTEGRATION_MESSAGE,
        "login_endpoint": "/api/university/v1/auth/login",
        "callback_endpoint": "/api/university/v1/auth/callback",
    }


@router.post("/auth/login")
def start_university_login(_: LoginInitiationRequest) -> None:
    _not_configured("authentication")


@router.get("/auth/callback")
def university_auth_callback() -> None:
    _not_configured("authentication callback")


@router.get("/student/profile")
def university_student_profile() -> None:
    _not_configured("student profile")


@router.get("/directory")
def university_directory() -> None:
    _not_configured("campus directory")
