import urllib.request
import json
import traceback

base_url = 'http://localhost:3000/api'

try:
    # 1. Login
    req = urllib.request.Request(f'{base_url}/auth/login', data=json.dumps({
        'username': 'ahmed',
        'password': '123'
    }).encode('utf-8'), headers={'Content-Type': 'application/json'})
    
    res = urllib.request.urlopen(req)
    data = json.loads(res.read())
    token = data.get('token')
    
    if token:
        # 3. Create ticket
        req = urllib.request.Request(f'{base_url}/support/tickets/create', data=json.dumps({
            'subject': 'Test Subject',
            'ticket_type': 'Complaint'
        }).encode('utf-8'), headers={'Content-Type': 'application/json', 'Authorization': f'Bearer {token}'})
        
        try:
            res = urllib.request.urlopen(req)
            out = "Create response: " + res.read().decode('utf-8') + "\n"
        except Exception as e:
            out = "Create error: " + str(e) + "\n"
            if hasattr(e, 'read'):
                out += "Error body: " + e.read().decode('utf-8') + "\n"
                
        # 4. Get tickets
        req = urllib.request.Request(f'{base_url}/support/tickets', headers={'Authorization': f'Bearer {token}'})
        try:
            res = urllib.request.urlopen(req)
            out += "List response: " + res.read().decode('utf-8') + "\n"
        except Exception as e:
            out += "List error: " + str(e) + "\n"
            if hasattr(e, 'read'):
                out += "Error body: " + e.read().decode('utf-8') + "\n"
        
        with open('debug_api.txt', 'w') as f:
            f.write(out)
    else:
        with open('debug_api.txt', 'w') as f:
            f.write('No token')
except Exception as e:
    with open('debug_api.txt', 'w') as f:
        f.write(traceback.format_exc())
        if hasattr(e, 'read'):
            f.write("\n" + e.read().decode('utf-8'))
