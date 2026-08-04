import json

try:
    with open('backend/datadump.json', 'r', encoding='utf-8') as f:
        data = json.load(f)
        
    emails = {}
    for item in data:
        if item.get('model') == 'api.user' or item.get('model') == 'auth.user' or item.get('model') == 'api.customuser': # depends on user model name
            pk = item.get('pk')
            fields = item.get('fields', {})
            email = fields.get('email')
            if email:
                if email in emails:
                    print(f"Duplicate email found: {email} at pk {pk} and pk {emails[email]}")
                else:
                    emails[email] = pk
            if pk == 16:
                print(f"User 16: {email}")
except Exception as e:
    print(e)
