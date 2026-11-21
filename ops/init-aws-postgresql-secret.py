#!/usr/bin/env python3
"""Initialize the lab's empty Secrets Manager entry without displaying credentials."""

import json
import secrets
import subprocess
import sys
import tempfile


SECRET_NAME = "cloud-native-lab/postgresql"
AWS_COMMAND = [
    "aws", "--profile", "cloud-native-lab", "--region", "eu-north-1",
    "--no-cli-pager", "--output", "json", "secretsmanager",
]


def aws_json(*arguments):
    result = subprocess.run(
        [*AWS_COMMAND, *arguments], capture_output=True, text=True, check=True
    )
    return json.loads(result.stdout)


def main():
    metadata = aws_json("describe-secret", "--secret-id", SECRET_NAME)
    if metadata.get("DeletedDate"):
        raise RuntimeError("Secret silinmek üzere işaretlenmiş; önce durumunu kontrol et.")
    if metadata.get("VersionIdsToStages"):
        print("Secret zaten bir değer içeriyor. Mevcut kullanıcı adı ve parola değiştirilmedi.")
        return

    credentials = {"username": "orders_admin", "password": secrets.token_urlsafe(32)}
    # NamedTemporaryFile is private (0600) and removed on normal/error exits.
    # Pass only its path to the CLI, never the password in process arguments.
    with tempfile.NamedTemporaryFile(mode="w+", encoding="utf-8", suffix=".json") as handle:
        json.dump(credentials, handle)
        handle.flush()
        aws_json(
            "put-secret-value", "--secret-id", SECRET_NAME,
            "--secret-string", f"file://{handle.name}",
        )
    print(f"Kullanıcı adı ve rastgele parola AWS'ye kaydedildi: {SECRET_NAME}")
    print("Parola ekrana yazılmadı; geçici dosya silindi.")


if __name__ == "__main__":
    try:
        main()
    except subprocess.CalledProcessError as error:
        print(error.stderr.strip(), file=sys.stderr)
        sys.exit(1)
    except (OSError, RuntimeError, ValueError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
