import re

path = r'C:\Users\user\.gemini\antigravity-ide\brain\418e1968-4c99-460f-a9c6-9fa694134048\.system_generated\logs\transcript_full.jsonl'
with open(path, 'r', encoding='utf-8') as f:
    for line_idx, line in enumerate(f):
        if '<!-- Interactive Logic & SVG Emblems -->' in line and 'function checkPlayerId' in line:
            start_script = line.find('<script>')
            end_script = line.find('</script>', start_script)
            if start_script != -1 and end_script != -1:
                script_content = line[start_script:end_script+9]
                # decode unicode escapes if any
                try:
                    script_content = script_content.encode().decode('unicode_escape')
                except:
                    pass
                with open('scratch/original_script.js', 'w', encoding='utf-8') as out:
                    out.write(script_content)
                print(f"Saved original script ({len(script_content)} bytes) from line {line_idx}")
                break
