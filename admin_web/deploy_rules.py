"""Deploy the Realtime Database rules in ``database.rules.json``.

The project does not ship the Firebase CLI, so this uses the Firebase
Database REST API with the service account already configured in ``.env``.

Usage:
    python deploy_rules.py
"""

import json
from datetime import datetime
from pathlib import Path

import requests
from google.auth.transport.requests import Request
from google.oauth2 import service_account

from env_config import get_database_url, get_service_account_path

SCOPES = [
    "https://www.googleapis.com/auth/firebase.database",
    "https://www.googleapis.com/auth/userinfo.email",
]


def deploy() -> None:
    db_url = get_database_url().rstrip("/")
    rules_path = Path(__file__).resolve().parent / "database.rules.json"

    with rules_path.open("r", encoding="utf-8") as fh:
        rules = json.load(fh)

    credentials = service_account.Credentials.from_service_account_file(
        get_service_account_path(), scopes=SCOPES
    )
    credentials.refresh(Request())
    params = {"access_token": credentials.token}

    current = requests.get(
        f"{db_url}/.settings/rules.json", params=params, timeout=30
    )
    current.raise_for_status()

    backup = rules_path.parent / f"database.rules.backup.{datetime.now():%Y%m%d_%H%M%S}.json"
    backup.write_text(current.text, encoding="utf-8")
    print(f"Current rules backed up to {backup}")

    response = requests.put(
        f"{db_url}/.settings/rules.json", params=params, json=rules, timeout=30
    )
    print(f"Deploy status: {response.status_code} {response.text}")

    deployed = requests.get(
        f"{db_url}/.settings/rules.json", params=params, timeout=30
    )
    print(f"Active rules: {deployed.text}")


if __name__ == "__main__":
    deploy()
