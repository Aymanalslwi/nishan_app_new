import os
import sys
import tarfile
import io

try:
    import paramiko
except ImportError:
    print("[!] Error: paramiko is not installed. Run: backend\\.venv\\Scripts\\pip install paramiko", flush=True)
    sys.exit(1)

import getpass
HOST = os.environ.get("VPS_HOST", "201.79.10.142")
PORT = int(os.environ.get("VPS_PORT", "22"))
USER = os.environ.get("VPS_USER", "root")
PASS = os.environ.get("VPS_PASSWORD") or getpass.getpass("Enter VPS password: ")
REMOTE_BACKEND = "/var/www/nishan/backend"

def should_skip(path):
    normalized = path.replace("\\", "/").lower()
    if "__pycache__" in normalized or normalized.endswith(".pyc"):
        return True
    if "--include-static" not in sys.argv and "dashboard/static" in normalized:
        return True
    return False

def main():
    print("=" * 55, flush=True)
    print("       Nishan App - VPS Automated Deployment       ", flush=True)
    print("=" * 55, flush=True)

    base_dir = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "backend"))
    if not os.path.exists(base_dir):
        print(f"[!] Error: backend directory not found at {base_dir}", flush=True)
        sys.exit(1)

    print("[1/4] Preparing package in memory...", flush=True)
    buf = io.BytesIO()
    with tarfile.open(fileobj=buf, mode="w:gz") as tar:
        for item in ["api", "dashboard", "config.json"]:
            p = os.path.join(base_dir, item)
            if os.path.exists(p):
                tar.add(p, arcname=item, filter=lambda ti: None if should_skip(ti.name) else ti)
        
        urls_file = os.path.join(base_dir, "nishan_project", "urls.py")
        if os.path.exists(urls_file):
            tar.add(urls_file, arcname="nishan_project/urls.py")

    buf.seek(0)
    package_size = len(buf.getvalue())
    print(f"      Package ready ({package_size / 1024:.1f} KB)", flush=True)

    print(f"[2/4] Connecting to VPS ({HOST})...", flush=True)
    client = paramiko.SSHClient()
    client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
    
    try:
        client.connect(HOST, port=PORT, username=USER, password=PASS, timeout=15)
    except Exception as e:
        print(f"[!] SSH Connection Failed: {e}", flush=True)
        sys.exit(1)

    print("[3/4] Uploading package to server via SFTP...", flush=True)
    sftp = client.open_sftp()
    remote_archive = "/tmp/nishan_update.tar.gz"
    try:
        sftp.remove(remote_archive)
    except IOError:
        pass
    buf.seek(0)
    sftp.putfo(buf, remote_archive)
    sftp.close()

    print("[4/4] Extracting files and restarting Nishan service...", flush=True)
    bash_commands = (
        f"tar -xzf {remote_archive} -C {REMOTE_BACKEND}/ && "
        f"rm -f {remote_archive} && "
        f"cd {REMOTE_BACKEND} && "
        f"source venv/bin/activate && "
        f"if [ -f .env ]; then set -a && source .env && set +a; fi && "
        f"python manage.py migrate --noinput && "
        f"systemctl restart nishan && "
        f"systemctl is-active nishan"
    )

    stdin, stdout, stderr = client.exec_command(bash_commands)
    output = stdout.read().decode("utf-8").strip()
    errors = stderr.read().decode("utf-8").strip()

    client.close()

    if "active" in output:
        print("=" * 55, flush=True)
        print("  [SUCCESS] Server updated and service is ACTIVE!  ", flush=True)
        print("  URL: https://nishan-app.site/free-fire-check/    ", flush=True)
        print("=" * 55, flush=True)
    else:
        print(f"[!] Output:\n{output}", flush=True)
        if errors:
            print(f"[!] Errors:\n{errors}", flush=True)

if __name__ == "__main__":
    main()
