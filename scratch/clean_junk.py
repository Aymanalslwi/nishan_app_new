path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# Marker after new FFIntelligenceEngine:
target_old_junk = """        };
                const activeName = activeSkill.character || 'تاتسويا';"""

target_end_junk = """        };

        // 3. ROAST TONE TOGGLE"""

start_pos = content.find("const activeName = activeSkill.character || 'تاتسويا';")
end_pos = content.find("// 3. ROAST TONE TOGGLE")

if start_pos != -1 and end_pos != -1:
    print(f"Removing junk from {start_pos} to {end_pos} (length: {end_pos - start_pos})")
    content = content[:start_pos] + "\n        " + content[end_pos:]
    with open(path, 'w', encoding='utf-8') as out:
        out.write(content)
    print("Successfully cleaned up old leftover code!")
else:
    print("Could not find junk markers!")
