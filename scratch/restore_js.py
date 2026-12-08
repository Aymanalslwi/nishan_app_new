import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    html_content = f.read()

with open('scratch/full_render_code.js', 'r', encoding='utf-8') as f:
    full_render_lines = f.readlines()

# Clean lines 1 to 568 of full_render_code.js
# line 569 was the cut off of fallbackSvg
cut_index = -1
for i, l in enumerate(full_render_lines):
    if 'fallbackSvg = ' in l:
        cut_index = i
        break

print(f"fallbackSvg found at line {cut_index+1}")
clean_prefix_code = "".join(full_render_lines[:cut_index])

# The completed fallbackSvg and elite pass section:
elite_pass_completion = """            const fallbackSvg = `data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'><polygon points='50,5 92,25 92,72 50,95 8,72 8,25' fill='${isOwned ? '%23b45309' : '%23334155'}' stroke='${isOwned ? '%23f59e0b' : '%2364748b'}' stroke-width='3'/><text x='50' y='55' font-family='Arial' font-size='22' font-weight='bold' fill='white' text-anchor='middle'>EP</text><text x='50' y='75' font-family='Arial' font-size='14' fill='white' text-anchor='middle'>S${p.season}</text></svg>`;
                    return `
                        <div class="pass-item-card ${isOwned ? 'owned' : 'unowned'}">
                            <div class="pass-season-label" style="color: ${isOwned ? '#f59e0b' : '#94a3b8'}; font-weight: 800;">EP S${p.season}</div>
                            <div class="bp-badge-icon">
                                <img src="${badgeImgUrl || fallbackSvg}" onerror="this.src='${fallbackSvg}'" style="width: 44px; height: 44px; object-fit: contain;">
                            </div>
                            <div class="pass-badges-val" style="${isOwned ? 'color: #ffd700; font-weight: 800;' : 'color: #94a3b8;'}">
                                ${isOwned ? '<span>👑</span>' : '<span style="opacity: 0.5;">🔒</span>'}
                                <span>${p.badge_cnt || 0}</span>
                            </div>
                        </div>
                    `;
                }).join('');
                document.getElementById('elitePassesBlock').style.display = 'block';
            } else {
                document.getElementById('elitePassesBlock').style.display = 'none';
            }

"""

full_missing_block = clean_prefix_code + elite_pass_completion

# Now in html_content, find the gap between:
# `localStorage.setItem(storageKey, JSON.stringify(currentSnapshot));\n        }`
# AND
# `// 8. Guild & Pet`
target_needle = "localStorage.setItem(storageKey, JSON.stringify(currentSnapshot));\n        }\n\n        // 8. Guild & Pet"
if target_needle not in html_content:
    # Try more flexible search
    print("Exact needle not found, looking for regex...")
    pattern = re.compile(r'(localStorage\.setItem\(storageKey,\s*JSON\.stringify\(currentSnapshot\)\);\s*\}\s*)(// 8\.\s*Guild\s*&\s*Pet)', re.DOTALL)
    m = pattern.search(html_content)
    if m:
        replacement = m.group(1) + "\n\n" + full_missing_block + "\n\n        " + m.group(2)
        new_html = pattern.sub(replacement, html_content, count=1)
        with open(path, 'w', encoding='utf-8') as out:
            out.write(new_html)
        print("Successfully inserted missing JS block via regex!")
    else:
        print("Error: Could not find insertion spot!")
else:
    new_html = html_content.replace(target_needle, "localStorage.setItem(storageKey, JSON.stringify(currentSnapshot));\n        }\n\n" + full_missing_block + "\n        // 8. Guild & Pet")
    with open(path, 'w', encoding='utf-8') as out:
        out.write(new_html)
    print("Successfully inserted missing JS block via exact match!")
