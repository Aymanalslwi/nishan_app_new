from urllib.parse import urlparse
url = urlparse("postgresql://postgres.sclycdsjzzkysvdyeudd:Ayman770622872%23@aws-0-us-east-1.pooler.supabase.com:5432/postgres")
print("USERNAME:", url.username)
print("PASSWORD:", url.password)
