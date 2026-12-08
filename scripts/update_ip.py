import socket
import os
import re

def get_local_ip():
    """Get the local IP address of the machine."""
    try:
        # This trick gets the IP address used for external communication
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        # Fallback to hostname
        try:
            return socket.gethostbyname(socket.gethostname())
        except:
            return "127.0.0.1"

def update_constants_file(ip):
    """Update the apiBaseUrl in constants.dart."""
    # Find the root directory (assuming script is in /scripts)
    script_dir = os.path.dirname(os.path.abspath(__file__))
    root_dir = os.path.dirname(script_dir)
    constants_path = os.path.join(root_dir, 'frontend', 'lib', 'utils', 'constants.dart')

    if not os.path.exists(constants_path):
        print(f"Error: Could not find constants.dart at {constants_path}")
        return False

    new_url = f"http://{ip}:3000/api"
    
    with open(constants_path, 'r', encoding='utf-8') as f:
        content = f.read()

    # Regex to find the apiBaseUrl line
    pattern = r"static const String apiBaseUrl = 'http://[^']*';"
    replacement = f"static const String apiBaseUrl = '{new_url}';"
    
    if re.search(pattern, content):
        new_content = re.sub(pattern, replacement, content)
        with open(constants_path, 'w', encoding='utf-8') as f:
            f.write(new_content)
        print(f"Successfully updated API URL to: {new_url}")
        return True
    else:
        print("Error: Could not find apiBaseUrl pattern in constants.dart")
        return False

if __name__ == "__main__":
    ip = get_local_ip()
    update_constants_file(ip)
    print("===================================================")
    print(f" [OK] Detected IP Address : {ip}")
    print(f" [PC] Localhost Link      : http://127.0.0.1:3000")
    print(f" [Phone] Network Link     : http://{ip}:3000")
    print(f" [Phone] API URL          : http://{ip}:3000/api")
    print("===================================================")
