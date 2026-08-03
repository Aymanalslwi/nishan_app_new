import subprocess
import json

try:
    result = subprocess.run(['git', 'ls-tree', '-r', 'HEAD', 'backend/media'], capture_output=True, text=True)
    with open('git_media.txt', 'w') as f:
        f.write(result.stdout)
except Exception as e:
    with open('git_media.txt', 'w') as f:
        f.write(str(e))
