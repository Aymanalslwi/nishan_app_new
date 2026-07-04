import urllib.request
import urllib.parse
import json

base_url = 'http://localhost:3000/api'

# 1. Register
req = urllib.request.Request(f'{base_url}/auth/register', data=json.dumps({
    'username': 'testuser123',
    'email': 'testuser123@example.com',
    'password': 'password123',
    'otp_code': '123456'
}).encode('utf-8'), headers={'Content-Type': 'application/json'})
try:
    urllib.request.urlopen(req)
except Exception as e:
    print("Register error:", e)

# 2. Login
req = urllib.request.Request(f'{base_url}/auth/login', data=json.dumps({
    'username': 'testuser123',
    'password': 'password123'
}).encode('utf-8'), headers={'Content-Type': 'application/json'})
try:
    res = urllib.request.urlopen(req)
    data = json.loads(res.read())
    token = data.get('token')
except Exception as e:
    print("Login error:", e)
    token = None

if token:
    print("Got token!")
    # 3. Create ticket
    req = urllib.request.Request(f'{base_url}/support/tickets/create', data=json.dumps({
        'subject': 'Test Subject',
        'ticket_type': 'Complaint'
    }).encode('utf-8'), headers={'Content-Type': 'application/json', 'Authorization': f'Bearer {token}'})
    try:
        res = urllib.request.urlopen(req)
        print("Create response:", res.read().decode('utf-8'))
    except Exception as e:
        print("Create error:", e)
        if hasattr(e, 'read'):
            print("Error body:", e.read().decode('utf-8'))
            
    # 4. Get tickets
    req = urllib.request.Request(f'{base_url}/support/tickets', headers={'Authorization': f'Bearer {token}'})
    try:
        res = urllib.request.urlopen(req)
        print("List response:", res.read().decode('utf-8'))
    except Exception as e:
        print("List error:", e)
        if hasattr(e, 'read'):
            print("Error body:", e.read().decode('utf-8'))
