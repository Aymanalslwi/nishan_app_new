import paramiko
import os

host = '201.79.10.142'
user = 'root'
# use default keys

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
client.connect(host, username=user)

sftp = client.open_sftp()
sftp.put(
    'backend/dashboard/templates/dashboard/settings.html',
    '/opt/nishan_backend/dashboard/templates/dashboard/settings.html'
)
sftp.put(
    'backend/dashboard/views.py',
    '/opt/nishan_backend/dashboard/views.py'
)
sftp.close()

stdin, stdout, stderr = client.exec_command('systemctl restart nishan')
print("Restart status:", stdout.read().decode())
client.close()
print("Upload successful!")
