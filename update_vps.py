import sys
import base64
import os
import subprocess

views_path = '/opt/nishan_backend/dashboard/views.py'
with open(views_path, 'r', encoding='utf-8') as f:
    views_content = f.read()

views_content = views_content.replace(
    "standard_keys = ['APP_NAME', 'APP_STATUS', 'ZAINCASH_API_KEY', 'TWILIO_SMS_KEY', 'SUPPORT_WHATSAPP']",
    "standard_keys = ['APP_NAME', 'APP_STATUS', 'ZAINCASH_API_KEY', 'TWILIO_SMS_KEY', 'SUPPORT_WHATSAPP', 'APP_VERSION', 'FORCE_UPDATE']"
)
views_content = views_content.replace(
    "Setting.objects.create(key=key, value='Nishan App' if key=='APP_NAME' else ('active' if key=='APP_STATUS' else ''))",
    "Setting.objects.create(key=key, value='Nishan App' if key=='APP_NAME' else ('active' if key=='APP_STATUS' else ('1.0.0' if key=='APP_VERSION' else ('False' if key=='FORCE_UPDATE' else ''))))"
)
with open(views_path, 'w', encoding='utf-8') as f:
    f.write(views_content)

settings_path = '/opt/nishan_backend/dashboard/templates/dashboard/settings.html'
with open(settings_path, 'r', encoding='utf-8') as f:
    settings_content = f.read()

if 'APP_VERSION' not in settings_content:
    search_str = '''                <div>
                    <label class="block text-sm font-medium text-slate-400 mb-1">رقم واتساب الدعم الفني</label>
                    <input type="text" name="SUPPORT_WHATSAPP" value="{{ settings_dict.SUPPORT_WHATSAPP|default:'' }}" placeholder="مثال: 9647700000000" class="w-full bg-dark border border-white/10 rounded-lg px-4 py-2.5 text-white outline-none focus:border-primary transition-colors">
                </div>'''
    replace_str = search_str + '''
                <div>
                    <label class="block text-sm font-medium text-slate-400 mb-1">إصدار التطبيق (APP_VERSION)</label>
                    <input type="text" name="APP_VERSION" value="{{ settings_dict.APP_VERSION|default:'1.0.0' }}" class="w-full bg-dark border border-white/10 rounded-lg px-4 py-2.5 text-white outline-none focus:border-primary transition-colors">
                </div>
                <div>
                    <label class="block text-sm font-medium text-slate-400 mb-1">التحديث الإجباري (FORCE_UPDATE)</label>
                    <select name="FORCE_UPDATE" class="w-full bg-dark border border-white/10 rounded-lg px-4 py-2.5 text-white outline-none focus:border-primary transition-colors cursor-pointer">
                        <option value="False" {% if settings_dict.FORCE_UPDATE == 'False' or not settings_dict.FORCE_UPDATE %}selected{% endif %}>معطل (False)</option>
                        <option value="True" {% if settings_dict.FORCE_UPDATE == 'True' %}selected{% endif %}>مفعل إجبارياً (True)</option>
                    </select>
                </div>'''
    settings_content = settings_content.replace(search_str, replace_str)
    settings_content = settings_content.replace(
        "{% if setting.key != 'SUPPORT_WHATSAPP' %}",
        "{% if setting.key != 'SUPPORT_WHATSAPP' and setting.key != 'APP_VERSION' and setting.key != 'FORCE_UPDATE' %}"
    )
    with open(settings_path, 'w', encoding='utf-8') as f:
        f.write(settings_content)

subprocess.run(["systemctl", "restart", "nishan"])
print("Updated and restarted")
