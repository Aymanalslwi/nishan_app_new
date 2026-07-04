import json
import sys

transcript_path = r"C:\Users\user\.gemini\antigravity\brain\73a3d5a5-6857-423f-ab1c-2d9b72c00aad\.system_generated\logs\transcript.jsonl"

modified_files = set()

with open(transcript_path, 'r', encoding='utf-8') as f:
    for line in f:
        try:
            data = json.loads(line)
            if data.get('type') == 'replace_file_content' or data.get('type') == 'write_to_file':
                # Parse tool calls to see arguments if it's a model step, but actually the status=DONE step has the tool call? 
                pass
            # Or look at tool_calls in MODEL steps
            if 'tool_calls' in data:
                for tc in data['tool_calls']:
                    func = tc.get('function', {})
                    name = func.get('name')
                    if name in ['replace_file_content', 'write_to_file', 'multi_replace_file_content']:
                        args = func.get('arguments', {})
                        if isinstance(args, str):
                            try:
                                args = json.loads(args)
                            except:
                                pass
                        if isinstance(args, dict):
                            target = args.get('TargetFile')
                            if target:
                                modified_files.add(target)
        except Exception as e:
            pass

print("Modified files in previous conversation:")
for f in modified_files:
    print(f)
