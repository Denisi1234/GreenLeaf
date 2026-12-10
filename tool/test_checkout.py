"""Run Flutter tests against a private PHP server with a disposable SQLite DB.

Use python tool/test_checkout.py [test/file_test.dart ...]. PHP and Flutter
must be on PATH, or set PHP_BIN and FLUTTER_ROOT. No SMS credentials are used.
"""
import hashlib
import os
from pathlib import Path
import secrets
import shutil
import socket
import sqlite3
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timezone

ROOT = Path(__file__).resolve().parents[1]


def main():
    php = os.environ.get("PHP_BIN") or shutil.which("php")
    sdk = os.environ.get("FLUTTER_ROOT")
    if sdk:
        cache = Path(sdk) / "bin" / "cache"
        dart = cache / "dart-sdk" / "bin" / ("dart.exe" if os.name == "nt" else "dart")
        flutter = [str(dart), str(cache / "flutter_tools.snapshot"), "--suppress-analytics"]
    else:
        flutter = [shutil.which("flutter") or "flutter"]
    if not php:
        raise SystemExit("Set PHP_BIN to the PHP executable with PDO SQLite.")
    with tempfile.TemporaryDirectory() as tmp:
        fixture = Path(tmp) / "backend"
        shutil.copytree(ROOT / "backend", fixture,
                        ignore=shutil.ignore_patterns(".env*", "storage", "tests", "*.log"))
        (fixture / "storage").mkdir()
        database = fixture / "storage" / "test.sqlite"
        env = {**os.environ, "DB_DSN": "sqlite:" + str(database), "FORCE_HTTPS": "false",
               "ALLOW_REGISTRATION": "true", "NEXTSMS_USERNAME": "", "NEXTSMS_PASSWORD": "",
               "NEXTSMS_ENDPOINT": "http://127.0.0.1:1/disabled", "CI": "true",
               "FLUTTER_SUPPRESS_ANALYTICS": "true"}
        subprocess.run([php, str(fixture / "bin" / "migrate.php")], env=env, check=True)
        phone = "255711112222"
        code = str(secrets.randbelow(900000) + 100000)
        with sqlite3.connect(database) as db:
            db.execute("INSERT INTO otp_verifications (phone, code_hash, attempts, expires_at, created_at) VALUES (?, ?, 0, ?, ?)",
                       (phone, hashlib.sha256((phone + ":" + code).encode()).hexdigest(),
                        int(time.time()) + 3600, datetime.now(timezone.utc).isoformat()))
        db.close()
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        host = f"127.0.0.1:{port}"
        server = subprocess.Popen([php, "-S", host, "-t", str(fixture / "public"),
                                   str(fixture / "public" / "index.php")], env=env,
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            for _ in range(100):
                if server.poll() is not None:
                    raise RuntimeError("PHP test server exited during startup")
                try:
                    with socket.create_connection(("127.0.0.1", port), timeout=0.2):
                        break
                except OSError:
                    time.sleep(0.1)
            else:
                raise RuntimeError("PHP test server did not start")
            return subprocess.call(flutter + ["test", "--no-pub", "--reporter", "expanded",
                                   "--dart-define=API_TEST_URL=http://" + host + "/api",
                                   "--dart-define=API_TEST_OTP_CODE=" + code] + sys.argv[1:],
                                   cwd=ROOT, env=env)
        finally:
            server.terminate()
            server.wait()


if __name__ == "__main__":
    sys.exit(main())
