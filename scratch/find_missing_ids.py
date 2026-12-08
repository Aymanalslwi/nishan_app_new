import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    html = f.read()

# Find all IDs defined in the HTML
html_ids = set(re.findall(r'id=["\']([a-zA-Z0-9_\-]+)["\']', html))
print(f"Total HTML IDs found: {len(html_ids)}")

# Find all script content
script_match = re.search(r'<script\b[^>]*>(.*?)</script>', html, re.DOTALL)
if script_match:
    script = script_match.group(1)
    
    # Find all document.getElementById calls in the script
    get_elem_ids = re.findall(r'getElementById\(["\']([a-zA-Z0-9_\-]+)["\']\)', script)
    print(f"Total getElementById calls: {len(get_elem_ids)}")
    
    missing_ids = []
    for elem_id in set(get_elem_ids):
        if elem_id not in html_ids:
            # check how it's used
            # is it unchecked? e.g. document.getElementById('...').innerText
            pattern = re.compile(rf'document\.getElementById\(["\']{elem_id}["\']\)(\.[a-zA-Z0-9_]+)')
            matches = pattern.findall(script)
            missing_ids.append((elem_id, matches))
            
    print(f"\nMissing IDs in HTML ({len(missing_ids)}):")
    for mid, usages in missing_ids:
        print(f"  ID '{mid}' - DIRECT USAGES WITHOUT NULL CHECK: {usages}")
