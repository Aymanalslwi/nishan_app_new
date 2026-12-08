import json

path = r'C:\Users\user\.gemini\antigravity-ide\brain\418e1968-4c99-460f-a9c6-9fa694134048\.system_generated\logs\transcript_full.jsonl'
with open(path, 'r', encoding='utf-8') as f:
    for line in f:
        if 'function checkPlayerId()' in line:
            # Parse json step or search substring
            idx = line.find('function checkPlayerId()')
            # Let's see how much content follows
            chunk = line[idx:idx+15000]
            with open('scratch/extracted_js.txt', 'w', encoding='utf-8') as out:
                out.write(chunk)
            print("Extracted", len(chunk), "chars to scratch/extracted_js.txt")
            break
