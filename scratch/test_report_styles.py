import json

with open('scratch/player_1533256573.json', 'r', encoding='utf-8') as f:
    d = json.load(f)

# Prototype the dynamic JS generator in Python to test its variety and quality
def generate_report(d, style_index=0):
    name = d.get('nickname') or 'مقاتل'
    uid = d.get('uid') or ''
    lvl = int(d.get('level') or 0)
    likes = int(d.get('likes') or 0)
    days = int(d.get('account_days') or 0)
    created = d.get('created_at') or ''
    br = (d.get('br_rank_title') or '').lower()
    cs = (d.get('cs_rank_title') or '').lower()
    
    stats = d.get('stats', {}).get('squad') or {}
    hs = float(stats.get('headshot_rate') or 0)
    kd = float(stats.get('kd') or 0)
    kills = int(stats.get('kills') or 0)
    
    passes = d.get('passes') or {}
    bp_owned = int(passes.get('booyah_owned') or 0)
    ep_owned = int(passes.get('elite_owned') or 0)
    total_passes = bp_owned + ep_owned

    # Standout observations
    standouts = []
    
    # 1. Grandmaster / Rank check
    if 'غراند' in br or 'grandmaster' in br or 'غراند' in cs or 'grandmaster' in cs:
        standouts.append(f"👑 <strong>قمة الهرم التنافسي:</strong> الحساب متوج برتبة <span style='color:#fbbf24; font-weight:800;'>غراند ماستر (Grandmaster)</span>، وهي أعلى رتبة باللعبة ونخبة النخبة اللي قليل جداً يوصلون لها.")
    elif 'ماستر' in br or 'master' in br or 'بطولي' in br:
        standouts.append(f"⚔️ <strong>هيبة المحترفين:</strong> رتبة <span style='color:#fbbf24;'>{d.get('br_rank_title')}</span> تؤكد أنه لاعب رانكد ثقيل يفرض سيطرته في برمودا.")

    # 2. Insane Headshot rate check (> 80% or > 100%)
    if hs >= 80:
        standouts.append(f"🎯 <strong>رقم قياسي ملفت:</strong> نسبة الهيدشوت خارقة للطبيعة (<span style='color:#ef4444; font-weight:800;'>{hs}%</span> بعدد {stats.get('headshots', 0)} طلقة رأس)! دقة تصويب مرعبة وسحب إيم ميكانيكي حاسم.")
    elif hs >= 40:
        standouts.append(f"🎯 <strong>قناص محترف:</strong> نسبة هيدشوت قوية ({hs}%) تدل على إتقان سحب الإيم والإنهاء السريع.")

    # 3. Massive Popularity (Likes)
    if likes >= 5000:
        standouts.append(f"🔥 <strong>شعبية طاغية:</strong> يمتلك رصيد إعجابات ضخم يتجاوز <span style='color:#f59e0b;'>{likes:,} لايك</span>، مما يعكس تفاعل واسع وشهرة واضحة بين مجتمع اللاعبين.")

    # 4. OG Veteran check (2019 or earlier)
    if days > 1800 or (created and any(y in created for y in ['2017', '2018', '2019'])):
        year = created.split('-')[0] if created else '2019'
        standouts.append(f"⏳ <strong>أصالة وعراقة (OG):</strong> حساب قديم من عام <span style='color:#38bdf8;'>{year}</span> (أكثر من {days:,} يوم)، شهد بدايات اللعبة والمواسم الكلاسيكية الأولى.")

    # 5. Passes collector
    if total_passes >= 10:
        standouts.append(f"💎 <strong>خزانة سيزونات ثرية:</strong> يمتلك {total_passes} مواسم فايرباس وباس مفعلة ({bp_owned} Booyah + {ep_owned} Elite Pass)، ما يعني دولاب مليان نوادر وسكنات أسطورية.")

    # Styles
    styles = [
        # Style 0: الحماسي الإمبراطوري
        f"🏆 <strong>تقييم الحساب — النمط الحماسي:</strong><br>" +
        f"أهلاً بالمقاتل <strong style='color:#fbbf24;'>{name}</strong> (#{uid})! " +
        f"أمامنا حساب استثنائي بمستوى <strong>{lvl}</strong> ومعدل K/D ({kd}). " +
        " ".join(standouts) +
        " الحساب متكامل هجومياً ومظهرياً، وحضوره في أي سكواد يعطي ثقل ورعب للخصوم قبل بدء النزال!",
        
        # Style 1: التحليلي التكتيكي الدقيق
        f"📊 <strong>تقييم الحساب — النمط التحليلي:</strong><br>" +
        f"قراءة الملف التنافسي للاعب <strong style='color:#fbbf24;'>{name}</strong>:<br>" +
        " • " + "<br> • ".join(standouts) +
        f"<br>💡 <strong>الخلاصة التكتيكية:</strong> أرقام الحساب في الباتل رويال تعكس أداءً احترافياً نادراً وتوجيهاً فعالاً للرصاص، مع سجل نظيف (100/100) ونشاط مستمر.",

        # Style 2: الملاحظات الذكية المركزة
        f"⚡ <strong>تقييم الحساب — رادار المميزات البارزة:</strong><br>" +
        f"اللاعب <strong style='color:#fbbf24;'>{name}</strong> يتميز بنقاط قوة تلفت الانتباه فوراً:<br>" +
        "<br>".join([f"✨ {s}" for s in standouts]) +
        f"<br>ملف متكامل ومبهر يجمع بين العراقة والمستوى العالي والأداء الاستعراضي!"
    ]
    return styles[style_index % len(styles)]

print("--- STYLE 0 ---")
print(generate_report(d, 0))
print("\n--- STYLE 1 ---")
print(generate_report(d, 1))
print("\n--- STYLE 2 ---")
print(generate_report(d, 2))
