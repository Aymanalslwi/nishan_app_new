import urllib.request, json, time

uid = '1533256573'
gateways = ['ME', 'IND', 'ID', 'BR', 'US', 'SAC', 'NA', 'SG', 'RU', 'VN', 'TH', 'TW', 'PK']

for gw in gateways:
    t0 = time.time()
    url = f'https://wzapi.vercel.app/get_all?uid={uid}&region={gw}'
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    try:
        with urllib.request.urlopen(req, timeout=3.5) as resp:
            raw = json.loads(resp.read().decode('utf-8', errors='ignore'))
            data = raw.get('data') or raw
            personal_show = data.get('personal_show') or {}
            basic = personal_show.get('basic_info') or data.get('basic_info') or {}
            nick = basic.get('nickname')
            print(f'{gw}: took {round(time.time()-t0, 2)}s, nickname={nick}')
            if nick:
                break
    except Exception as e:
        print(f'{gw}: took {round(time.time()-t0, 2)}s, error={e}')
