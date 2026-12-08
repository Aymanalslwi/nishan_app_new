import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

start_marker = "const FFIntelligenceEngine = {"
end_marker = "// 3. ROAST TONE TOGGLE"

start_pos = content.find(start_marker)
end_pos = content.find(end_marker)

print(f"start_pos: {start_pos}, end_pos: {end_pos}")

full_engine_js = """let currentReportModelIndex = 0;

        const FFIntelligenceEngine = {
            generateComprehensiveReport: function(d) {
                const name = d.nickname || 'اللاعب';
                const uid = d.uid || '00000';
                const lvl = parseInt(d.level) || 0;
                const likes = parseInt(d.likes) || 0;
                const created = d.created_at || '';
                const brTitle = (d.br_rank_title || '').trim();
                const csTitle = (d.cs_rank_title || '').trim();
                const brLower = brTitle.toLowerCase();
                
                const stats = (d.stats && d.stats.squad) ? d.stats.squad : {};
                const hsNum = parseFloat(stats.headshot_rate || 0);
                const kdVal = parseFloat(stats.kd || 0);
                const games = parseInt(stats.games || 0);
                const wins = parseInt(stats.wins || 0);
                const winRate = parseFloat(stats.win_rate || 0);
                const kills = parseInt(stats.kills || 0);
                const damage = parseInt(stats.damage || 0);
                const headshots = parseInt(stats.headshots || 0);
                
                const passes = d.passes || {};
                const bpOwned = parseInt(passes.booyah_owned || 0);
                const epOwned = parseInt(passes.elite_owned || 0);
                const totalPasses = bpOwned + epOwned;
                
                const isGm = brLower.includes('غراند') || brLower.includes('grandmaster');
                const isHeroic = brLower.includes('ماستر') || brLower.includes('بطولي') || brLower.includes('master');
                const isOg = created.includes('2019') || created.includes('2018') || created.includes('2017');

                // Pick model index
                currentReportModelIndex++;
                const modelChoice = currentReportModelIndex % 4;

                // MODEL 1: زاوية الأداء التنافسي والاشتباك (Combat & Aim Scout)
                if (modelChoice === 1) {
                    let p1 = [];
                    if (isGm) {
                        p1.push(`الوصول لرتبة <strong>غراند ماستر (${brTitle})</strong> بمستوى ${lvl} يضع اللاعب في قمة تصنيف السيرفر، رتبة تتطلب نفساً تنافسياً طويلاً واشتباكات رانك مكثفة.`);
                    } else if (isHeroic) {
                        p1.push(`التواجد في رتبة <strong>${brTitle}</strong> بمستوى ${lvl} يثبت أنه لاعب رانكد متمرس يتقن إدارة الزون وحسم نقاط الجيم.`);
                    } else {
                        p1.push(`المستوى الحالي (${lvl}) مع ${games.toLocaleString()} مباراة يعكس خبرة ميدانية كافية للعب بأريحية في مختلف الخرائط.`);
                    }

                    if (hsNum >= 80) {
                        p1.push(`الرقم الأكثر لفتاً للانتباه هو نسبة الهيدشوت (<span style="color:#ef4444; font-weight:800;">${hsNum}%</span> بعدد ${headshots.toLocaleString()} طلقة رأس)؛ هذا المعدل إما نتيجة إيم استثنائي وسحب شاشة دقيق في المسافات القريبة، أو لقطات محسوبة بعناية تجعل مواجهته المباشرة خطيرة جداً.`);
                    } else if (hsNum >= 40) {
                        p1.push(`نسبة الرأس البالغة (${hsNum}%) ممتازة وتوضح ثبات التصويب وسرعة إسقاط الأعداء قبل اكتمال ردة الفعل.`);
                    }

                    p1.push(`بمعدل K/D يبلغ (${kdVal}) ونسبة فوز (${winRate}%)، يميل اللاعب للاقتحام المباشر والنزال المفتوح أكثر من التريث الدفاعي.`);
                    return `🎯 <strong>نموذج الأداء التنافسي والاشتباك:</strong><br>` + p1.join(' ');
                }

                // MODEL 2: زاوية القيمة والاستثمار والنوادر (Collector Rarity)
                if (modelChoice === 2) {
                    let p2 = [];
                    if (isOg) {
                        const year = created ? created.split('-')[0] : '2019';
                        p2.push(`الحساب يتمتع بأقدمية وتاريخ عريق منذ عام <strong style="color:#38bdf8;">${year}</strong>، ما يجعله من الحسابات القديمة (OG) التي عاصرت نشأة فري فاير الأولى.`);
                    }
                    if (totalPasses >= 5) {
                        p2.push(`من زاوية المقتنيات، امتلاك <strong>${totalPasses} مواسم فايرباس</strong> (${bpOwned} Booyah Pass + ${epOwned} Elite Pass نادرة) يمنح الخزانة قيمة إضافية بالنظر إلى سكنات ورقصات السيزونات التي لم تعد تتكرر.`);
                    }
                    if (likes >= 3000) {
                        p2.push(`تجاوز الحساب حاجز <strong>${likes.toLocaleString()} لايك</strong> مع نقاط سلوك نظيفة (100/100) يعكس تقديراً واضحاً من مجتمع اللعبة وسجلاً خالياً من العقوبات.`);
                    }
                    p2.push(`ملف متراكم القيمة يجمع بين الهيبة الرقمية والندرة الزمنية.`);
                    return `💎 <strong>نموذج القيمة والنوادر التراكمية:</strong><br>` + p2.join(' ');
                }

                // MODEL 3: زاوية التكتيك وبناء السكواد (Tactical Squad Role)
                if (modelChoice === 3) {
                    let p3 = [];
                    p3.push(`قراءة المؤشرات التراكمية (${games.toLocaleString()} مباراة سكواد، ${kills.toLocaleString()} قتيل، وضرر إجمالي ${damage.toLocaleString()}) تضع اللاعب في دور <strong>المهاجم المتقدم (Entry Fragger)</strong>.`);
                    p3.push(`حجم الضرر المرتفع يوضح مسؤوليته المباشرة عن كسر خطوط دفاع الخصم وتوفير الأفضلية لزملائه في الاشتباك الأول.`);
                    if (hsNum >= 60) {
                        p3.push(`دقة الرأس المرتفعة تجعله حاسماً في نزالات الـ 1v1، حيث يحسم النتيجة في أجزاء من الثانية.`);
                    }
                    p3.push(`التحدي الحقيقي أمام هذا الأسلوب هو ضبط وتيرة الاندفاع في الزونات الضيقة لضمان حسم الجيم دون خسارة التيم.`);
                    return `⚔️ <strong>نموذج التكتيك ودور السكواد:</strong><br>` + p3.join(' ');
                }

                // MODEL 4: التقييم الرياضي المتزن (Scout Evaluation)
                let p4 = [];
                p4.push(`تقييم موضوعي ومباشر للحساب (#${uid}):`);
                if (isGm) p4.push(`رتبة الغراند ماستر (${brTitle}) تثبت تواجده في صفوة التنافس السنوي.`);
                p4.push(`أرقام الحساب خالية من التعقيد الزائد؛ نسبة رأس قوية (${hsNum}%)، ومعدل قتل متسق (${kdVal})، مع التزام عالي بالسلوك الرياضي.`);
                p4.push(`الحساب يعطي انطباعاً واضحاً عن لاعب جاهز للمعارك التنافسية والرومات الجادة بدون بهرجة مبالغة.`);
                return `⚖️ <strong>التقرير الرياضي المتزن (Scout Report):</strong><br>` + p4.join(' ');
            },

            generateAITitle: function(d) {
                const br = (d.br_rank_title || '').toLowerCase();
                const cs = (d.cs_rank_title || '').toLowerCase();
                const lvl = parseInt(d.level) || 0;
                if (br.includes('غراند') || cs.includes('غراند')) return "الإمبراطور الكاسح (Grandmaster) 👑";
                if (br.includes('ماستر') || cs.includes('ماستر')) return "سيد النزالات والماستر ⚔️";
                if (lvl >= 70) return "المخضرم العريق 🎖️";
                if (br.includes('بطولي')) return "البطل الأسطوري 🏆";
                return "صائد الرؤوس 🎯";
            }
        };"""

if start_pos != -1 and end_pos != -1:
    content = content[:start_pos] + full_engine_js + "\n\n        " + content[end_pos:]
    with open(path, 'w', encoding='utf-8') as out:
        out.write(content)
    print("Successfully restored full FFIntelligenceEngine!")
else:
    print("Could not find start/end positions!")
