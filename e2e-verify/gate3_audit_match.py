# -*- coding: utf-8 -*-
"""Gate3: check where SaaS logged the 22:38 match call."""
import sqlite3

conn = sqlite3.connect('/home/ubuntu/looma/data/looma.db', timeout=10)
cur = conn.cursor()
cur.execute("SELECT id, user_id, resume_id, title, created_at FROM match_reports ORDER BY created_at DESC LIMIT 3")
print('-- match_reports latest:')
for r in cur.fetchall():
    print('  id=%s user=%s resume_id=%s title=%s created=%s' % r)
cur.execute("SELECT name FROM pragma_table_info('usage_logs')")
cols = [r[0] for r in cur.fetchall()]
print('-- usage_logs columns:', cols)
if 'created_at' in cols:
    cur.execute("SELECT * FROM usage_logs ORDER BY created_at DESC LIMIT 3")
    for r in cur.fetchall():
        print('  usage:', str(r)[:220])
cur.execute("SELECT name FROM pragma_table_info('query_logs')")
qcols = [r[0] for r in cur.fetchall()]
print('-- query_logs columns:', qcols)
conn.close()
