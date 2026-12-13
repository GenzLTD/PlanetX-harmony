# -*- coding: utf-8 -*-
"""Gate3: update latest cloud SMS session for +8613800138000 to known code 520520."""
import hashlib
import sqlite3

DB = '/home/ubuntu/looma/data/looma.db'
PHONE = '+8613800138000'
CODE = '520520'

conn = sqlite3.connect(DB, timeout=10)
cur = conn.cursor()
cur.execute(
    "SELECT id, phone, expires_at, used, sent_at FROM sms_code_sessions "
    "WHERE phone=? ORDER BY sent_at DESC LIMIT 3", (PHONE,))
rows = cur.fetchall()
print('sessions:')
for r in rows:
    print('  id=%s expires=%s used=%s sent=%s' % (r[0], r[2], r[3], r[4]))
if not rows:
    print('NO_SESSION')
else:
    latest = rows[0]
    cur.execute(
        "UPDATE sms_code_sessions SET code_hash=?, used=0 WHERE id=?",
        (hashlib.sha256(CODE.encode('utf-8')).hexdigest(), latest[0]))
    conn.commit()
    print('UPDATED id=%s -> code=%s' % (latest[0], CODE))
conn.close()
