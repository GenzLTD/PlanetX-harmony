# -*- coding: utf-8 -*-
"""Gate 2 SaaS unauthenticated checks against api.szbolent.com"""
import json
import urllib.request
import urllib.error

BASE = 'https://api.szbolent.com'


def call(method, path, body=None, timeout=25):
    url = BASE + path
    data = json.dumps(body).encode('utf-8') if body is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={'Content-Type': 'application/json'})
    try:
        r = urllib.request.urlopen(req, timeout=timeout)
        return r.status, r.read().decode('utf-8')
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode('utf-8')
    except Exception as e:  # noqa
        return -1, str(e)


def main():
    # 1. match unauth (no consent/no login) -> expect 401/403 envelope, not 405/500
    code, body = call('POST', '/v1/jobs/match',
                      {'resume_text': '测试工程师，五年后端开发经验，熟悉Python与Rust'})
    print('[match unauth]', code, body[:220])

    # 2. application unauth -> expect 401 envelope
    code, body = call('POST', '/v1/application',
                      {'resume_id': 'x', 'job_id': 'y'})
    print('[application unauth]', code, body[:220])

    # 3. jobs/match with empty body -> envelope
    code, body = call('POST', '/v1/jobs/match', {})
    print('[match empty]', code, body[:220])

    # 4. companies counts aggregate (81c074b fix evidence)
    code, body = call('GET', '/v1/companies')
    data = json.loads(body)
    items = data.get('companies', [])
    zero = sum(1 for c in items if (c.get('job_count') or 0) == 0)
    print('[companies] total=%s returned=%d job_count==0: %d, counts=%s' %
          (data.get('total'), len(items), zero, json.dumps(data.get('counts'), ensure_ascii=False)[:160]))

    # 5. jd-match endpoints absent on SaaS (terminal-only) -> 404/405 expected
    code, body = call('POST', '/v1/jobs/jd-match', {'jd_text': 'x', 'resume_id': '1'})
    print('[jd-match on saas]', code, body[:160])
    code, body = call('GET', '/v1/jobs/jd-match/1')
    print('[jd-match poll on saas]', code, body[:160])


if __name__ == '__main__':
    main()
