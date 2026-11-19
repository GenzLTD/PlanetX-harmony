#!/usr/bin/env python3
"""简历栈可复跑 e2e（e2e-resume-upload 与 .tmp-pg 冒烟合并）+ 106 现网只读巡检。

全栈模式（栈主机网关，写库）：

    GATEWAY=http://<栈主机IP>:3333 python3 scripts/e2e-resume-stack.py

默认网关是 http://127.0.0.1:3333，账号是名册 beta_supporter（日配额不封顶）。
beta_free 的简历解析一天只有 3 次，不要用它复测。
检查：登录、consent、模板、屏蔽词、文本 parse/ingest、列表、详情、权限、
职位匹配、multipart 上传、列表 +1、PDF 返回 convert_failed。
栈主机上若能连本机 genzltd，再核对 resume_parse 日配额 +1（其余机器自动跳过）。

【已废弃】vultr 现网全量（api.genz.ltd，写库）。该域名已移出白名单，勿再照下方
示例执行；现网只读巡检见下方 readonly 模式。vultr 轨 beta_supporter 的 UUID 与 looma
名册不同，经 E2E_USER_ID 覆盖；vultr 轨没有 templates/blacklist/detail/
permission 端点（looma 栈网关独有），脚本按 /health 的 deploy_track 自动跳过。
文本 parse 若返回「AI 服务暂不可用」则跳过（现网模型未配置或上游失败，不是
账号问题）。PDF 在转换失败时仍要求 422 convert_failed；vultr 上 MarkItDown
若已转出文本、随后模型不可用，上传是 200 partial，同样跳过。
配额只在网关是本机时读 genzltd.quota_records；打到远端时本机行对不上，跳过。
仅存档（勿跑，域名已出白名单）：

    GATEWAY=https://api.genz.ltd \
        E2E_USER_ID=9d171561-d154-46b3-b375-c25e95231d4a \
        python3 scripts/e2e-resume-stack.py

只读巡检模式（106 腾讯云 looma 现网，不写任何数据）：

    GATEWAY=http://106.52.73.17 CANARY_PASSWORD=<cloudtest 密码> \
        python3 scripts/e2e-resume-stack.py --readonly

检查：/health（deploy_track=looma、tip=deploy_tip、锁 62cfa101… 无漂移，
升级后改 EXPECTED_TIP）、微信假 code 必须 400 wechat_error（不允许 dev mode 放行）、
cloudtest 账本登录、Fleet106、5 职位。cloudtest 密码不进仓库，经 CANARY_PASSWORD 传入。
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
import uuid

GATEWAY = os.environ.get("GATEWAY", "http://127.0.0.1:3333").rstrip("/")
EMAIL = os.environ.get("E2E_EMAIL", "beta_supporter@looma.test")
PASSWORD = os.environ.get("E2E_PASSWORD", "looma123")
USER_ID = os.environ.get("E2E_USER_ID", "00000000-0000-4000-8000-000000000002")
SAMPLE = (
    "张三\n高级前端工程师\n5年经验\n技能：TypeScript、React、小程序\n"
    "教育：某某大学 计算机\n工作：某某科技 前端开发 2020-2025\n"
    "项目：PlanetX 本机联调验证"
)

READONLY = "--readonly" in sys.argv[1:] or os.environ.get("READONLY", "") not in ("", "0")
EXPECTED_TIP = os.environ.get("EXPECTED_TIP", "62cfa10118513d4c9819e7d198cb360d5999595d")
CANARY_EMAIL = os.environ.get("CANARY_EMAIL", "cloudtest@szbolent.com")
CANARY_PASSWORD = os.environ.get("CANARY_PASSWORD", "")
CANARY_FLEET = os.environ.get("CANARY_FLEET", "Fleet106")
FAKE_WX_CODE = os.environ.get("FAKE_WX_CODE", "e2e-readonly-fake-code")
JOBS_EXPECTED = int(os.environ.get("JOBS_EXPECTED", "5"))

_no_proxy = os.environ.get("NO_PROXY", os.environ.get("no_proxy", ""))
_gateway_host = urllib.parse.urlparse(GATEWAY).hostname or ""
if _gateway_host and _gateway_host not in [h.strip() for h in _no_proxy.split(",") if h.strip()]:
    os.environ["NO_PROXY"] = (_no_proxy + "," if _no_proxy else "") + _gateway_host

failures = 0


def say(ok: bool, message: str) -> None:
    global failures
    if not ok:
        failures += 1
    print(("ok  " if ok else "FAIL") + " " + message)


def request(method: str, path: str, token: str | None = None, body: bytes | None = None,
            content_type: str | None = None) -> tuple[int, bytes]:
    # 历史：旧 Vultr 轨（api.genz.ltd，已废弃）的 WAF 拒绝无 UA 的裸 urllib 请求；
    # UA 头对现网 WAF 同样必要，保留。
    headers = {"User-Agent": "planetx-harmony-e2e/1.0"}
    if token:
        headers["Authorization"] = "Bearer " + token
    if content_type:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(
        GATEWAY + path, data=body, headers=headers, method=method
    )
    try:
        with urllib.request.urlopen(req, timeout=90) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as err:
        return err.code, err.read()


def json_request(method: str, path: str, token: str | None = None,
                 payload: dict | None = None) -> tuple[int, object]:
    body = None
    content_type = None
    if payload is not None:
        body = json.dumps(payload, ensure_ascii=False).encode()
        content_type = "application/json"
    status, raw = request(method, path, token=token, body=body, content_type=content_type)
    data = None
    if raw:
        try:
            data = json.loads(raw)
        except ValueError:
            data = None
    return status, data


def multipart(filename: str, content: bytes, mime: str) -> tuple[str, bytes]:
    boundary = "----harmony-e2e-" + uuid.uuid4().hex
    body = (
        f"--{boundary}\r\n"
        f'Content-Disposition: form-data; name="file"; filename="{filename}"\r\n'
        f"Content-Type: {mime}\r\n\r\n"
    ).encode() + content + f"\r\n--{boundary}--\r\n".encode()
    return f"multipart/form-data; boundary={boundary}", body


def llm_unavailable(payload: object) -> bool:
    """现网模型未配置、欠费或上游失败。解析是 500，上传是 200 partial。"""
    if not isinstance(payload, dict):
        return False
    if payload.get("hint") == "llm_unavailable":
        return True
    blob = " ".join(str(payload.get(key) or "") for key in ("error", "message"))
    return "AI 服务暂不可用" in blob


def local_gateway() -> bool:
    host = (urllib.parse.urlparse(GATEWAY).hostname or "").lower()
    return host in ("127.0.0.1", "localhost", "::1")


def quota_used(user_id: str) -> int | None:
    # 配额行在网关所在库。打到 vultr 时本机 genzltd 没有这些用户，空结果不是用量 0。
    if not local_gateway():
        return None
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


def readonly_main() -> int:
    print(f"gateway {GATEWAY} (readonly)")
    if not CANARY_PASSWORD:
        print("FAIL 需要 CANARY_PASSWORD（106 cloudtest 账号密码，不进仓库）")
        return 1

    status, health = json_request("GET", "/health")
    health = health if isinstance(health, dict) else {}
    tip = health.get("git_commit")
    say(
        status == 200 and health.get("status") == "ok"
        and health.get("service") == "looma-backend",
        f"health -> {status} service={health.get('service')}",
    )
    say(
        health.get("deploy_track") == "looma"
        and health.get("looma_sha_kind") == "deploy_tip"
        and tip == health.get("looma_sha"),
        f"deploy_track={health.get('deploy_track')} "
        f"tip={str(tip)[:12]} kind={health.get('looma_sha_kind')}",
    )
    say(tip == EXPECTED_TIP, f"tip 钉版 {EXPECTED_TIP[:12]} 无漂移（实际 {str(tip)[:12]}）")

    status, wechat = json_request("POST", "/v1/auth/wechat",
                                  payload={"code": FAKE_WX_CODE})
    wechat = wechat if isinstance(wechat, dict) else {}
    say(
        status == 400 and wechat.get("error") == "wechat_error",
        f"微信假 code 被拒 {status} {wechat.get('error')}（不允许 dev mode 放行）",
    )

    status, login = json_request("POST", "/v1/auth/login",
                                 payload={"email": CANARY_EMAIL, "password": CANARY_PASSWORD})
    login = login if isinstance(login, dict) else {}
    user = login.get("user") or {}
    token = login.get("access_token")
    say(
        status == 200 and bool(token) and user.get("email") == CANARY_EMAIL,
        f"cloudtest 账本登录 -> {status} id={user.get('id')}",
    )
    if not token:
        print(f"{failures or 1} failed")
        return 1

    status, mine = json_request("GET", "/v1/game/fleet/mine", token=token)
    mine = mine if isinstance(mine, dict) else {}
    fleet = mine.get("fleet") or {}
    say(
        status == 200 and fleet.get("name") == CANARY_FLEET,
        f"fleet {fleet.get('name')} members={mine.get('member_count')}",
    )

    status, jobs = json_request("GET", "/v1/jobs/list", token=token)
    jobs = jobs if isinstance(jobs, dict) else {}
    say(
        status == 200 and jobs.get("total") == JOBS_EXPECTED,
        f"职位 total={jobs.get('total')} 期望 {JOBS_EXPECTED}",
    )

    if failures:
        print(f"{failures} failed")
        return 1
    print("readonly inspection passed")
    return 0


def main() -> int:
    print(f"gateway {GATEWAY}")

    # 识别部署轨：vultr 现网没有 looma 栈网关的 templates/blacklist/detail/permission
    track = ""
    try:
        status, health = json_request("GET", "/health")
        if status == 200 and isinstance(health, dict):
            track = str(health.get("deploy_track") or "")
            print(
                f"health ok track={track or '?'} "
                f"tag={health.get('vultr_tag') or health.get('looma_sha_kind') or ''}"
            )
    except Exception:
        print("health probe skipped (gateway 无 /health)")
    looma_only = track != "vultr"

    status, login = json_request(
        "POST",
        "/v1/auth/login",
        payload={"email": EMAIL, "password": PASSWORD},
    )
    login = login if isinstance(login, dict) else {}
    user = login.get("user") or {}
    token = login.get("access_token")
    say(status == 200 and bool(token) and user.get("id") == USER_ID,
        f"login {EMAIL} -> {user.get('id')}")
    if not token:
        print(f"{failures or 1} failed")
        return 1

    status, _ = json_request(
        "POST", "/v1/compliance/consent/grant",
        token=token, payload={"scope": "jobseeker_core"},
    )
    say(status == 200, f"consent grant -> {status}")

    if looma_only:
        status, _ = json_request("GET", "/v1/resume/templates", token=token)
        say(status == 200, f"templates -> {status}")

        status, _ = json_request("GET", "/v1/resume/blacklist", token=token)
        say(status == 200, f"blacklist -> {status}")
    else:
        print("skip templates/blacklist (vultr 轨无此端点)")

    status, parsed = json_request("POST", "/v1/resume/parse", token=token,
                                  payload={"text": SAMPLE})
    parsed = parsed if isinstance(parsed, dict) else {}
    extracted = parsed.get("extracted") if status == 200 else None
    if status != 200 and llm_unavailable(parsed):
        print(f"skip parse (AI 暂不可用) -> {status}")
    else:
        say(status == 200, f"parse -> {status} {parsed.get('error') or ''}".rstrip())

    ingest_payload = {"markdown": SAMPLE, "filename": "e2e.md"}
    if isinstance(extracted, dict) and extracted:
        ingest_payload["extracted"] = extracted
    status, ingested = json_request("POST", "/v1/resume/ingest", token=token,
                                    payload=ingest_payload)
    ingested = ingested if isinstance(ingested, dict) else {}
    text_id = str(ingested.get("resume_id") or "")
    say(status == 200 and text_id != "", f"ingest -> {status} id={text_id}")

    status, listed = json_request("GET", "/v1/resume/list", token=token)
    listed = listed if isinstance(listed, dict) else {}
    total_before_upload = listed.get("total")
    ids = [str(item.get("id")) for item in listed.get("resumes") or []]
    say(status == 200 and isinstance(total_before_upload, int),
        f"list before upload total={total_before_upload}")
    if text_id:
        say(text_id in ids, f"list contains ingest id {text_id}")

    if text_id and looma_only:
        status, _ = json_request("GET", f"/v1/resume/{text_id}", token=token)
        say(status == 200, f"detail {text_id} -> {status}")
        status, _ = json_request("GET", f"/v1/resume/{text_id}/permission", token=token)
        say(status == 200, f"permission get -> {status}")
        status, _ = json_request(
            "PUT", f"/v1/resume/{text_id}/permission", token=token,
            payload={"visibility": "private", "grants": []},
        )
        say(status == 200, f"permission put -> {status}")
    elif text_id:
        print("skip detail/permission (vultr 轨无此端点)")

    status, _ = json_request("POST", "/v1/jobs/match", token=token,
                             payload={"resume_text": SAMPLE})
    say(200 <= status < 300, f"jobs match -> {status}")

    used_before = quota_used(USER_ID)
    filename = f"harmony-e2e-{uuid.uuid4().hex[:8]}.txt"
    content_type, body = multipart(
        filename,
        "姓名: 鸿蒙联调\n技能: Rust\n".encode(),
        "text/plain",
    )
    status, raw = request("POST", "/v1/resume/upload", token=token, body=body,
                          content_type=content_type)
    uploaded = json.loads(raw) if raw else {}
    upload_id = str(uploaded.get("resume_id") or "")
    upload_status = uploaded.get("status")
    say(
        status == 200 and upload_id != "" and upload_status in ("complete", "partial"),
        f"upload {filename} -> {status} id={upload_id} status={upload_status}",
    )
    say(
        upload_status != "complete" or isinstance(uploaded.get("extracted"), dict),
        "llm extracted object when status=complete",
    )

    status, after = json_request("GET", "/v1/resume/list", token=token)
    after = after if isinstance(after, dict) else {}
    ids = [str(item.get("id")) for item in after.get("resumes") or []]
    say(
        isinstance(total_before_upload, int)
        and after.get("total") == total_before_upload + 1
        and upload_id in ids,
        f"list after upload total={after.get('total')} contains {upload_id}",
    )

    content_type, body = multipart("not-a-resume.pdf", b"%PDF-1.4\n", "application/pdf")
    status, raw = request("POST", "/v1/resume/upload", token=token, body=body,
                          content_type=content_type)
    rejected = json.loads(raw) if raw else {}
    if status == 422 and rejected.get("error") == "convert_failed":
        say(True, f"pdf rejected {status} convert_failed")
    elif status == 200 and llm_unavailable(rejected):
        print(
            "skip pdf convert_failed "
            f"(已转出文本，AI 暂不可用) status={rejected.get('status')}"
        )
    else:
        say(
            False,
            f"pdf rejected {status} {rejected.get('error')}",
        )

    used_after = quota_used(USER_ID)
    if used_before is None or used_after is None:
        why = "远端网关不读本机 genzltd" if not local_gateway() else "读不到 genzltd.quota_records"
        print(f"skip quota row ({why})")
    else:
        say(used_after == used_before + 1, f"resume_parse quota {used_before} -> {used_after}")

    if failures:
        print(f"{failures} failed")
        return 1
    print("resume stack e2e passed")
    return 0


if __name__ == "__main__":
    if READONLY:
        sys.exit(readonly_main())
    sys.exit(main())
