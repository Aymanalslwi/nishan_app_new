import json

with open('scratch/player_1533256573.json', 'r', encoding='utf-8') as f:
    d = json.load(f)

def build_models(d):
    name = d.get('nickname') or 'اللاعب'
    uid = d.get('uid') or ''
    lvl = int(d.get('level') or 0)
    likes = int(d.get('likes') or 0)
    created = d.get('created_at') or ''
    br = (d.get('br_rank_title') or '').strip()
    
    stats = d.get('stats', {}).get('squad') or {}
    hs = float(stats.get('headshot_rate') or 0)
    kd = float(stats.get('kd') or 0)
    games = int(stats.get('games') or 0)
    wins = int(stats.get('wins') or 0)
    win_rate = float(stats.get('win_rate') or 0)
    kills = int(stats.get('kills') or 0)
    damage = int(stats.get('damage') or 0)
    headshots = int(stats.get('headshots') or 0)
    
    passes = d.get('passes') or {}
    bp_owned = int(passes.get('booyah_owned') or 0)
    ep_owned = int(passes.get('elite_owned') or 0)
    total_passes = bp_owned + ep_owned
    
    is_gm = 'غراند' in br.lower() or 'grandmaster' in br.lower()
    is_og = '2019' in created or '2018' in created or '2017' in created
    
    # Model 1: القوة التنافسية ولقطات الاشتباك
    m1_parts = []
    if is_gm:
        m1_parts.append(f"الوصول لرتبة <strong>غراند ماستر ({br})</strong> بمستوى {lvl} يؤكد أن اللاعب يفرض نفوذاً حقيقياً في السيرفر ولا يكتفي بالمستويات الشرفية.")
    if hs >= 80:
        m1_parts.append(f"الرقم اللافت والملهم للجدل هنا هو نسبة الهيدشوت (<span style='color:#ef4444; font-weight:800;'>{hs}%</span> بعدد {headshots:,} طلقة رأس)؛ هذا المعدل إما يعكس إيماً جراحياً استثنائياً وسرعة فائقة في سحب الشاشة، أو لقطات مكثفة في مواجهات قريبة جداً.")
    elif hs >= 40:
        m1_parts.append(f"نسبة الهيدشوت ({hs}%) تظهر تركيزاً واضحاً على القتل النظيف وتفوقاً في معارك المسافات المتوسطة.")
    m1_parts.append(f"بمعدل K/D يبلغ ({kd}) ونسبة انتصارات ({win_rate}%)، أسلوبه هجومي مباشر يميل للاقتحام والاشتباك أكثر من الحذر أو الكمبرة للحفاظ على الرانك.")
    m1 = f"🎯 <strong>نموذج الأداء التنافسي والاشتباك:</strong><br>" + " ".join(m1_parts)

    # Model 2: قيمة الحساب والنوادر والفايرباس
    m2_parts = []
    if is_og:
        m2_parts.append(f"الحساب يتمتع بأقدمية واضحة من عام <strong style='color:#38bdf8;'>{created.split('-')[0]}</strong>، ما يضعه ضمن فئة قدماء اللعبة (OG) الذين عاصروا أسلوب فري فاير الكلاسيكي.")
    if total_passes >= 5:
        m2_parts.append(f"من ناحية المقتنيات، امتلاك <strong>{total_passes} مواسم فايرباس</strong> ({bp_owned} Booyah Pass + {ep_owned} Elite Pass قديمة) يعطي الحساب ثقلاً كبيراً من حيث الرقصات وسكنات السيزونات التي لم تعد متاحة حالياً.")
    if likes >= 3000:
        m2_parts.append(f"تجاوز الحساب حاجز <strong>{likes:,} إعجاب</strong> مع نزاهة كاملة (100/100) يعكس تقديراً واحتراماً واسعاً من رفاق اللعب والكلانات دون تسجيل عقوبات سلوكية.")
    m2 = f"💎 <strong>نموذج القيمة والنوادر التراكمية:</strong><br>" + " ".join(m2_parts)

    # Model 3: التحليل التكتيكي ودور اللاعب في السكواد
    m3_parts = []
    m3_parts.append(f"قراءة الأرقام الحيوية ({games:,} مباراة سكواد، {kills:,} قتيل، وضرر إجمالي {damage:,}) تضع اللاعب في خانة 'المهاجم المتقدم (Entry Fragger)'.")
    m3_parts.append("معدل إلحاق الضرر المرتفع يثبت أنه العنصر الأساسي في تفكيك دفاعات الخصم وفتح الخريطة لبقية التيم.")
    if hs >= 70:
        m3_parts.append("دقة الرأس العالية تجعله كابوساً في النزالات 1 ضد 1، حيث ينهي المواجهة في أجزاء من الثانية قبل ردة فعل المنافس.")
    m3_parts.append("التحدي التكتيكي الوحيد أمامه هو الحفاظ على وتيرة البقاء في الدقائق الأخيرة من الزون في مواجهة سكوادات منظمة.")
    m3 = f"⚔️ <strong>نموذج التكتيك ودور السكواد:</strong><br>" + " ".join(m3_parts)

    # Model 4: التقييم الرياضي المتزن (Scout Report)
    m4_parts = []
    m4_parts.append(f"تقرير تقييمي موضوعي للاعب <strong style='color:#fbbf24;'>{name}</strong>:")
    m4_parts.append(f"الحساب يجمع بين رتبة النخبة ({br})، والخبرة المتراكمة، ونسبة تصويب غير تقليدية ({hs}%).")
    m4_parts.append("البروفايل خالٍ من الحشو والاستعراض الزائد، ويوضح تركيزاً مكثفاً على النتائج المباشرة في ساحة المعركة.")
    m4_parts.append("نموذج لحساب منافس جاهز للبطولات والرومات المغلقة على مستوى السيرفر.")
    m4 = f"⚖️ <strong>التقرير الرياضي المتزن:</strong><br>" + " ".join(m4_parts)

    return [m1, m2, m3, m4]

models = build_models(d)
for i, m in enumerate(models):
    print(f"\n--- MODEL {i+1} ---")
    print(m)
