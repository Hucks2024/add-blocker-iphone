"""Checks the signing secrets, repairs copy-and-paste damage to the key and writes it to a file.

Usage: prepare_signing.py <key file to write>
Reads KEY_ID, ISSUER_ID, TEAM_ID and KEY from the environment. Never prints their values.
"""
import os, re, subprocess, sys

CHECKS = {
    "KEY_ID": ("ASC_KEY_ID", r"[A-Z0-9]{10}", "10 capital letters and numbers"),
    "TEAM_ID": ("APPLE_TEAM_ID", r"[A-Z0-9]{10}", "10 capital letters and numbers"),
    "ISSUER_ID": ("ASC_ISSUER_ID", r"[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}", "a long ID with four dashes"),
}


def repair(text):
    """Rebuilds the key from its letters, whatever happened to the line breaks and dashes."""
    text = re.sub(r"(BEGIN|END)\s+(EC\s+)?PRIVATE\s+KEY", " ", text)
    body = re.sub(r"[^A-Za-z0-9+/]", "", text)
    body += "=" * (-len(body) % 4)
    lines = "\n".join(body[i:i + 64] for i in range(0, len(body), 64))
    return body, f"-----BEGIN PRIVATE KEY-----\n{lines}\n-----END PRIVATE KEY-----\n"


def main():
    problems = []
    for variable, (secret, pattern, looks_like) in CHECKS.items():
        value = os.environ.get(variable, "")
        if not value:
            problems.append(f"{secret} is missing.")
        elif not re.fullmatch(pattern, value):
            problems.append(f"{secret} doesn't look right. It should be {looks_like}, with no spaces.")

    raw = os.environ.get("KEY", "")
    if not raw.strip():
        problems.append("ASC_KEY_P8 is missing.")
    else:
        body, pem = repair(raw)
        path = sys.argv[1]
        with open(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as file:
            file.write(pem)
        valid = subprocess.run(["openssl", "pkey", "-in", path, "-noout"], capture_output=True).returncode == 0
        if not valid:
            os.remove(path)
            hint = "It's too short, so part of it is missing" if len(body) < 180 else \
                "It has extra text in it" if len(body) > 230 else "Some of it is wrong"
            problems.append(f"ASC_KEY_P8 isn't a working key. {hint} ({len(body)} characters, and about 200 "
                            "are expected). Copy all the text in the key file again.")

    for problem in problems:
        print(f"::error::{problem} See TESTFLIGHT.md.")
    if problems:
        sys.exit(1)
    print("All four secrets look right.")


if __name__ == "__main__":
    main()
