import sqlite3
import os

try:
    conn = sqlite3.connect('db.sqlite3')
    cur = conn.cursor()
    cur.execute("SELECT name FROM sqlite_master WHERE type='table';")
    tables = [t[0] for t in cur.fetchall()]

    if "api_supportticket" not in tables:
        cur.execute('''
            CREATE TABLE api_supportticket (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                status VARCHAR(20) NOT NULL,
                created_at DATETIME NOT NULL,
                updated_at DATETIME NOT NULL,
                user_id INTEGER NOT NULL UNIQUE REFERENCES api_user(id)
            )
        ''')
        cur.execute('''
            CREATE TABLE api_supportmessage (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                message TEXT,
                image VARCHAR(100),
                is_admin_reply BOOLEAN NOT NULL,
                created_at DATETIME NOT NULL,
                ticket_id INTEGER NOT NULL REFERENCES api_supportticket(id)
            )
        ''')
        conn.commit()
        msg = "Tables created successfully."
    else:
        msg = "Tables already exist."
    
    with open('db_out.txt', 'w') as f:
        f.write(msg + "\n" + str(tables))
except Exception as e:
    with open('db_out.txt', 'w') as f:
        f.write("Error: " + str(e))
