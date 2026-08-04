import psycopg2
import sys

pw = "Ayman770622872#"
# Test 1: Direct IPv4/IPv6 domain
try:
    conn = psycopg2.connect(
        dbname="postgres",
        user="postgres",
        password=pw,
        host="db.solycdsjzzkysvdyeudd.supabase.co",
        port="5432",
        connect_timeout=5
    )
    print("Success: Direct connection worked!")
    conn.close()
    sys.exit(0)
except Exception as e:
    print(f"Direct connection failed: {e}")

# Test 2: Pooler
try:
    conn = psycopg2.connect(
        dbname="postgres",
        user="postgres.solycdsjzzkysvdyeudd",
        password=pw,
        host="aws-0-us-east-1.pooler.supabase.com",
        port="6543",
        connect_timeout=5
    )
    print("Success: Pooler connection worked!")
    conn.close()
    sys.exit(0)
except Exception as e:
    print(f"Pooler connection failed: {e}")
