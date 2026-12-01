from __future__ import annotations

import smtplib
from email.message import EmailMessage

from app.config import Settings


def send_action_email(settings: Settings, recipient: str, subject: str, token: str, purpose: str) -> None:
    """Send a one-time code. Tokens are never logged or returned by the API."""
    if not settings.smtp_host or not settings.email_from_address:
        raise RuntimeError("Email delivery is not configured")

    if purpose == "verify_email":
        intro = "Use this code to verify your Khazaen Al-Huda email address."
    elif purpose == "password_reset":
        intro = "Use this code to reset your Khazaen Al-Huda account password."
    else:
        raise ValueError("Unsupported email action")

    message = EmailMessage()
    message["Subject"] = subject
    message["From"] = settings.email_from_address
    message["To"] = recipient
    message.set_content(
        f"{intro}\n\n{token}\n\n"
        "This code is single-use and expires soon. If you did not request it, ignore this email."
    )

    with smtplib.SMTP(settings.smtp_host, settings.smtp_port, timeout=12) as client:
        client.ehlo()
        if settings.smtp_starttls:
            client.starttls()
            client.ehlo()
        if settings.smtp_username:
            client.login(settings.smtp_username, settings.smtp_password or "")
        client.send_message(message)
