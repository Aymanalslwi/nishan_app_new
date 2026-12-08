import json

path = r'C:\Users\user\.gemini\antigravity-ide\brain\418e1968-4c99-460f-a9c6-9fa694134048\.system_generated\logs\transcript_full.jsonl'
with open(path, 'r', encoding='utf-8') as f:
    for i, line in enumerate(f):
        if i in (37, 46, 122):
            d = json.loads(line)
            c = d.get('content', '')
            with open(f'scratch/view_line_{i}.txt', 'w', encoding='utf-8') as out:
                out.write(c)
            print(f'Wrote scratch/view_line_{i}.txt (length {len(c)})')
