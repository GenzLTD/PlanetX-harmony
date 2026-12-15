# -*- coding: utf-8 -*-
"""对拍契约层探针：同一账号、同一网关、同一组接口。

本轮钉（本地轮）：
  网关   http://127.0.0.1:3333（Mac 本机 zervi-rust api-gateway，ZERVI_DEV_AUTH=1）
         iOS 模拟器直连 127.0.0.1:3333；鸿蒙真机经 Mac 局域网 IP 进同一实例；
         鸿蒙模拟器经 10.0.2.2:3333 进同一实例。三条路必须是同一个网关进程、同一个库。
  账号   pairtest@looma.test（jobseeker_core 已授）
  钉职位 nanyue-20261212-3409（营销（新基建）校招生 · 平安国际融资租赁）

用法：
  python3 pair_contract_probe.py [--base http://127.0.0.1:3333]
                                 [--email pairtest@looma.test]
                                 [--password pairtest123]

输出 KEY=VALUE。两端各跑一次，diff 为空即契约层通过。
USER_ID 不同就停（token 落错密钥/网关），后面的画面没有可比性——
pairtest 能过、szbenyx@163.com 不能过，就是因为一个落在本地密钥，一个落在生产。
"""
import argparse
import json
import sys
import urllib.error
import urllib.request

DEFAULT_BASE = 'http://127.0.0.1:3333'
DEFAULT_EMAIL = 'pairtest@looma.test'
DEFAULT_PASSWORD = 'pairtest123'


def call(method, path, body=None, token=None, timeout=30):
    url = path  # path 已是完整 URL
    data = json.dumps(body).encode('utf-8') if body is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={'Content-Type': 'application/json'})
    if token:
        req.add_header('Authorization', 'Bearer ' + token)
    try:
        r = urllib.request.urlopen(req, timeout=timeout)
        return r.status, r.read().decode('utf-8')
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode('utf-8')
    except Exception as e:  # noqa
        return -1, str(e)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--base', default=DEFAULT_BASE)
    ap.add_argument('--email', default=DEFAULT_EMAIL)
    ap.add_argument('--password', default=DEFAULT_PASSWORD)
    args = ap.parse_args()
    base = args.base.rstrip('/')

    print('GATEWAY=%s' % base)

    # 1. 登录：user.id 是全链的锚点
    code, body = call('POST', base + '/v1/auth/login',
                      {'email': args.email, 'password': args.password})
    if code != 200:
        print('LOGIN_STATUS=%s' % code)
        print('LOGIN_BODY=%s' % body[:200])
        print('RESULT=FAIL(登录未过，后面的画面没有可比性)')
        sys.exit(1)
    login = json.loads(body)
    token = login.get('token', '')
    user_id = (login.get('user') or {}).get('id', '')
    tier = (login.get('user') or {}).get('tier', '')
    print('LOGIN_STATUS=200')
    print('USER_ID=%s' % user_id)
    print('TIER=%s' % tier)

    # 2. 冷启动校验：profile 必须回到同一个 id
    code, body = call('GET', base + '/v1/auth/profile', token=token)
    print('PROFILE_STATUS=%s' % code)
    if code == 200:
        profile = json.loads(body)
        same = profile.get('id') == user_id
        print('PROFILE_ID_MATCH=%s' % ('true' if same else 'false'))
        if not same:
            print('RESULT=FAIL(profile id 与登录 id 不一致)')
            sys.exit(1)
    else:
        print('RESULT=FAIL(profile %s)' % code)
        sys.exit(1)

    # 3. 授权：jobseeker_core 是求职链的门
    code, body = call('GET', base + '/v1/compliance/consent/status', token=token)
    print('CONSENT_STATUS=%s' % code)
    if code == 200:
        status = json.loads(body).get('status', {})
        print('JOBSEEKER_CORE=%s' % str(status.get('jobseeker_core', False)).lower())
        print('ASK_RAG=%s' % str(status.get('ask_rag', False)).lower())

    # 4. 简历条数
    code, body = call('GET', base + '/v1/resume/list', token=token)
    print('RESUME_LIST_STATUS=%s' % code)
    if code == 200:
        data = json.loads(body)
        count = data.get('total', len(data.get('resumes', [])))
        print('RESUME_COUNT=%s' % count)

    # 5. 职位条数 + 钉住的职位必须还在
    code, body = call('GET', base + '/v1/jobs/list', token=token)
    print('JOBS_LIST_STATUS=%s' % code)
    pinned = 'nanyue-20261212-3409'
    if code == 200:
        jobs = json.loads(body).get('jobs', [])
        print('JOB_COUNT=%s' % len(jobs))
        hit = any((j.get('id') or j.get('job_id')) == pinned for j in jobs)
        print('PINNED_JOB_PRESENT=%s' % ('true' if hit else 'false'))

    print('RESULT=OK')


if __name__ == '__main__':
    main()
