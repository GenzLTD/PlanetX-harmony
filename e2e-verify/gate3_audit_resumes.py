# -*- coding: utf-8 -*-
"""Gate3: confirm new resume id on cloud for c4c96865."""
import sqlite3

conn = sqlite3.connect('/home/ubuntu/looma/data/looma.db', timeout=10)
cur = conn.cursor()
cur.execute(
    "SELECT id, title, file_size, created_at, status, substr(metadata,1,200) "
    "FROM documents WHERE doc_type='resume' "
    "AND metadata LIKE '%c4c96865%' "
    "ORDER BY created_at DESC LIMIT 6")
for r in cur.fetchall():
    print('resume id=%s title=%s size=%s created=%s status=%s' % r[:5])
    print('  meta=%s' % r[5])
conn.close()
