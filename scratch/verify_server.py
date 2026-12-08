import paramiko

client = paramiko.SSHClient()
client.set_missing_host_key_policy(paramiko.AutoAddPolicy())
client.connect('201.79.10.142', port=22, username='root', password='AYMAN770622872A', timeout=10)

cmd = 'curl -s -k -o /dev/null -w "%{http_code}" https://nishan-app.site/free-fire-check/'
stdin, stdout, stderr = client.exec_command(cmd)
print("HTTPS Code on server:\n" + stdout.read().decode('utf-8').strip())

client.close()
