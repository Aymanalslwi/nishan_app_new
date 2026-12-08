import re

path = r'C:\Users\user\.gemini\antigravity-ide\brain\418e1968-4c99-460f-a9c6-9fa694134048\.system_generated\logs\transcript_full.jsonl'
with open(path, 'r', encoding='utf-8') as f:
    for line in f:
        if 'function renderPlayerProfile(' in line:
            idx = line.find('function renderPlayerProfile(')
            chunk = line[idx:idx+25000]
            with open('scratch/render_player_profile_raw.txt', 'w', encoding='utf-8') as out:
                out.write(chunk)
            print("Extracted", len(chunk), "chars to scratch/render_player_profile_raw.txt")
            break
