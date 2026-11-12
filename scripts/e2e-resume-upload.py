#!/usr/bin/env python3
"""鸿蒙简历上传契约的可复跑检查。

其他机器对着栈主机网关跑，不要改默认 baseUrl：

    GATEWAY=http://<栈主机IP>:3333 python3 scripts/e2e-resume-upload.py

默认网关是 http://127.0.0.1:3333，账号是名册 beta_supporter（日配额不封顶）。
beta_free 的简历解析一天只有 3 次，栈主机 2026-11-13 已用满，当天不要用它复测。
检查：登录、纯文本上传入库、列表 total +1、PDF 返回 convert_failed。
栈主机上若能连本机 genzltd，再核对 resume_parse 日配额 +1。
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import uuid
import urllib.error
import urllib.request

GATEWAY = os.environ.get("GATEWAY", "http://127.0.0.1:3333").rstrip("/")
EMAIL = os.environ.get("E2E_EMAIL", "beta_supporter@looma.test")
PASSWORD = os.environ.get("E2E_PASSWORD", "looma123")
USER_ID = os.environ.get("E2E_USER_ID", "00000000-0000-4000-8000-000000000002")

failures = 0


def say(ok: bool, message: str) -> None:
    global failures
    if not ok:
        failures += 1
    print(("ok  " if ok else "FAIL") + " " + message)


def request(method: str, path: str, token: str | None = None, body: bytes | None = None,
            content_type: str | None = None) -> tuple[int, bytes]:
    headers = {}
    if token:
        headers["Authorization"] = "Bearer " + token
    if content_type:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(
        GATEWAY + path, data=body, headers=headers, method=method
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as err:
        return err.code, err.read()


def multipart(filename: str, content: bytes, mime: str) -> tuple[str, bytes]:
    boundary = "----harmony-e2e-" + uuid.uuid4().hex
    body = (
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="file"; filename="{filename}"\r\n'
        f"Content-Type: {mime}\r\n\r\n"
    ).encode() + content + f"\r\n--{boundary}--\r\n".encode()
    return f"multipart/form-data; boundary={boundary}", body


def quota_used(user_id: str) -> int | None:
    sql = (
        "SELECT COALESCE(used,0) FROM quota_records "
        "WHERE user_id = '%s' AND resource = 'resume_parse' AND date = to_char(CURRENT_DATE, 'YYYY-MM-DD');"
        % user_id
    )
    env = os.environ.copy()
    env.setdefault("PGPASSWORD", "postgres")
    try:
        out = subprocess.check_output(
            ["psql", "-h", "127.0.0.1", "-U", "postgres", "-d", "genzltd", "-At", "-c", sql],
            env=env,
            stderr=subprocess.DEVNULL,
            timeout=5,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    text = out.decode().strip()
    if not text:
        return 0
    try:
        return int(text.splitlines()[0])
    except ValueError:
        return None


def main() -> int:
    print(f"gateway {GATEWAY}")
    status, raw = request(
        "POST",
        "/v1/auth/login",
        body=json.dumps({"email": EMAIL, "password": PASSWORD}).encode(),
        content_type="application/json",
    )
    login = json.loads(raw) if status == 200 else {}
    user = login.get("user") or {}
    token = login.get("access_token")
    say(status == 200 and bool(token) and user.get("id") == USER_ID,
        f"login {EMAIL} -> {user.get('id')}")
    if not token:
        return 1

    status, raw = request("GET", "/v1/resume/list", token=token)
    before = json.loads(raw) if status == 200 else {}
    before_total = before.get("total")
    say(status == 200 and isinstance(before_total, int), f"list before total={before_total}")
    if not isinstance(before_total, int):
        return 1

    used_before = quota_used(USER_ID)
    filename = f"harmony-e2e-{uuid.uuid4().hex[:8]}.txt"
    content_type, body = multipart(
        filename,
        "姓名: 鸿蒙联调\n技能: Rust\n".encode(),
        "text/plain",
    )
    status, raw = request("POST", "/v1/resume/upload", token=token, body=body, content_type=content_type)
    uploaded = json.loads(raw) if raw else {}
    resume_id = str(uploaded.get("resume_id") or "")
    upload_status = uploaded.get("status")
    extracted = uploaded.get("extracted")
    say(
        status == 200 and resume_id != "" and upload_status in ("complete", "partial"),
        f"upload {filename} -> {status} id={resume_id} status={upload_status}",
    )
    say(
        upload_status != "complete" or isinstance(extracted, dict),
        "llm extracted object when status=complete",
    )

    status, raw = request("GET", "/v1/resume/list", token=token)
    after = json.loads(raw) if status == 200 else {}
    ids = [str(item.get("id")) for item in after.get("resumes") or []]
    say(
        after.get("total") == before_total + 1 and resume_id in ids,
        f"list after total={after.get('total')} contains {resume_id}",
    )

    content_type, body = multipart("not-a-resume.pdf", b"%PDF-1.4\n", "application/pdf")
    status, raw = request("POST", "/v1/resume/upload", token=token, body=body, content_type=content_type)
    rejected = json.loads(raw) if raw else {}
    say(
        status == 422 and rejected.get("error") == "convert_failed",
        f"pdf rejected {status} {rejected.get('error')}",
    )

    used_after = quota_used(USER_ID)
    if used_before is None or used_after is None:
        print("skip quota row (this machine cannot read genzltd.quota_records)")
    else:
        say(used_after == used_before + 1, f"resume_parse quota {used_before} -> {used_after}")

    if failures:
        print(f"{failures} failed")
        return 1
    print("resume upload e2e passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
