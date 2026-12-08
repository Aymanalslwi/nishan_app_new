import time, re, json, urllib.request, urllib.parse, concurrent.futures
import html

# Test the optimized logic for lookup_player
GATEWAYS = ['ME', 'BR', 'IND', 'ID', 'US', 'SAC', 'EU', 'RU', 'SG', 'VN', 'TH', 'TW', 'PK']

def test_fetch_gateway(clean_id, gw):
    url = f"https://wzapi.vercel.app/get_all?uid={clean_id}&region={gw}"
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "Mozilla/5.0", "Accept": "application/json"}
    )
    try:
        with urllib.request.urlopen(req, timeout=3.0) as response:
            if response.status == 200:
                raw = json.loads(response.read().decode('utf-8', errors='ignore'))
                data = raw.get('data') or raw
                personal_show = data.get('personal_show') or {}
                basic = personal_show.get('basic_info') or data.get('basic_info') or {}
                if basic.get('nickname'):
                    return {"status": "success", "gw": gw, "data": data, "basic": basic}
    except Exception:
        pass
    return None

def test_lookup(clean_id, region=None):
    t0 = time.time()
    gateways = list(GATEWAYS)
    if region and region.upper() not in ["AUTO", ""]:
        reg_clean = region.upper().strip()
        if reg_clean in gateways:
            gateways.remove(reg_clean)
        gateways.insert(0, reg_clean)

    # Concurrently check top gateways with 4.5s max timeout
    executor = concurrent.futures.ThreadPoolExecutor(max_workers=min(10, len(gateways)))
    try:
        future_to_gw = {executor.submit(test_fetch_gateway, clean_id, gw): gw for gw in gateways}
        for future in concurrent.futures.as_completed(future_to_gw, timeout=4.5):
            try:
                res = future.result()
                if res and res.get("status") == "success":
                    executor.shutdown(wait=False, cancel_futures=True)
                    print(f"Gateway hit: {res['gw']} in {round(time.time()-t0, 2)}s")
                    return res
            except Exception:
                pass
    except Exception as e:
        print(f"Concurrent timeout/error in {round(time.time()-t0, 2)}s: {e}")
    finally:
        executor.shutdown(wait=False, cancel_futures=True)

    # Immediate fallback to FreeFireMania
    print(f"Calling FreeFireMania fallback at {round(time.time()-t0, 2)}s...")
    t_fb = time.time()
    try:
        ff_url = f"https://www.freefiremania.com.br/profile/{clean_id}.html"
        req = urllib.request.Request(
            ff_url,
            headers={
                "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/122.0.0.0 Safari/537.36",
                "Accept": "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"
            }
        )
        with urllib.request.urlopen(req, timeout=4.0) as response:
            page_html = response.read().decode('utf-8', errors='ignore')
        
        has_stats = bool(re.search(r'perfil-chip-lvl|Account created|Level\s*\d+', page_html, re.IGNORECASE))
        if has_stats:
            name_match = re.search(r'Player Profile of (.*?) in Free Fire', page_html) or re.search(r'View (.*?)&#039;s Free Fire profile', page_html)
            nickname = html.unescape(name_match.group(1).strip()) if name_match else f"Player {clean_id}"
            print(f"Fallback SUCCESS: found {nickname} in {round(time.time()-t_fb, 2)}s (Total: {round(time.time()-t0, 2)}s)")
            return {"status": "success", "nickname": nickname, "source": "freefiremania"}
    except Exception as e:
        print(f"Fallback error: {e}")

    print(f"All failed in {round(time.time()-t0, 2)}s")
    return {"status": "error"}

print("Running test_lookup('1533256573')...")
res = test_lookup('1533256573')
print("Result:", res)
