import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Update text "التحليل الشامل بالذكاء الاصطناعي" -> "تقييم الحساب"
content = content.replace("التحليل الشامل بالذكاء الاصطناعي", "تقييم الحساب")
content = content.replace("تحليل الذكاء الاصطناعي التقديري", "تقييم الحساب التقديري")
content = content.replace("تقرير موحد يقرأ كافة تفاصيل وإحصائيات الحساب", "ملاحظات ذكية ترصد أبرز مميزات وإحصائيات الحساب")

# 2. Add last_login in renderPlayerProfile
# Find where resCreatedDate is set
target_created = "document.getElementById('resCreatedDate').innerText = 'أنشئ في: ' + (data.created_at || '-');"
replacement_created = target_created + "\n            const lastLoginEl = document.getElementById('resLastLogin');\n            if (lastLoginEl) lastLoginEl.innerText = data.last_login || 'نشط مؤخراً';"

if target_created in content:
    content = content.replace(target_created, replacement_created)
    print("Added last_login assignment in renderPlayerProfile!")
else:
    print("Warning: target_created not found!")

# 3. Move passesSection to be standalone and remove tabBtn_seasons
# Find tabBtn_seasons
tab_seasons_regex = re.compile(r'<button type="button" class="intel-tab-btn" id="tabBtn_seasons"[^>]*>.*?</button>\s*', re.DOTALL)
content = tab_seasons_regex.sub('', content)
print("Removed tabBtn_seasons from tabs nav!")

# Find passesSection inside panel_seasons
# panel_seasons had passesSection and wishlistSection
passes_section_start = content.find('<!-- Passes & Badges Section -->')
if passes_section_start == -1:
    passes_section_start = content.find('<div id="passesSection">')

wishlist_start = content.find('<!-- Wishlist Section -->')

if passes_section_start != -1 and wishlist_start != -1:
    passes_chunk = content[passes_section_start:wishlist_start].strip()
    # Remove passes_chunk from panel_seasons
    content = content[:passes_section_start] + content[wishlist_start:]
    
    # Also clean up empty panel_seasons if any
    # Now wrap passes_chunk in standalone section and place it right after Layer 3 (after intel-tabs profile-card closes)
    standalone_passes_html = f"""
                <!-- =======================================================
                     STANDALONE LAYER: سجل الفايرباس والتصاريح (FIRE PASSES)
                ======================================================= -->
                <div class="layer-section-header" style="margin-top: 28px;">
                    <div class="layer-section-title">
                        <svg viewBox="0 0 24 24" width="20" height="20" fill="currentColor" color="#f59e0b">
                            <polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2" />
                        </svg>
                        <span>سجل تصاريح الفايرباس وبطاقات النخبة (Passes History)</span>
                    </div>
                    <div class="layer-section-tag">عرض مباشر لجميع تصاريح ومواسم الحساب</div>
                </div>

                <div class="profile-card" id="standalonePassesCard" style="margin-bottom: 24px; padding: 22px;">
                    {passes_chunk}
                </div>
"""
    # Insert standalone_passes_html right after the closing </div> of the main dossier profile-card
    # Let's find where panel_guild ends
    panel_guild_end = content.find('</div>\n                </div>\n\n                <!-- =======================================================\n                     LAYER 4')
    if panel_guild_end == -1:
        # fallback
        panel_guild_end = content.find('id="panel_guild"')
        # find the closing of intel-tab-panel and its parent profile-card
        next_layer = content.find('class="layer-section-header"', panel_guild_end)
        content = content[:next_layer] + standalone_passes_html + "\n" + content[next_layer:]
    else:
        insert_pos = panel_guild_end + len('</div>\n                </div>\n')
        content = content[:insert_pos] + standalone_passes_html + content[insert_pos:]
        
    print("Successfully moved passesSection to a standalone, directly visible section!")
else:
    print(f"Could not find passes_section_start ({passes_section_start}) or wishlist_start ({wishlist_start})")

# 4. Now upgrade FFIntelligenceEngine.generateComprehensiveReport in JS
new_intelligence_engine = """        let currentReportStyleIndex = 0;

        const FFIntelligenceEngine = {
            generateComprehensiveReport: function(d) {
                const name = d.nickname || 'مقاتل';
                const uid = d.uid || '00000';
                const lvl = parseInt(d.level) || 0;
                const likes = parseInt(d.likes) || 0;
                const days = parseInt(d.account_days) || 0;
                const created = d.created_at || '';
                const brTitle = (d.br_rank_title || '').trim();
                const csTitle = (d.cs_rank_title || '').trim();
                const brLower = brTitle.toLowerCase();
                const csLower = csTitle.toLowerCase();
                
                const stats = (d.stats && d.stats.squad) ? d.stats.squad : {};
                const hsNum = parseFloat(stats.headshot_rate || 0);
                const kdVal = parseFloat(stats.kd || 0);
                const kills = parseInt(stats.kills || 0);
                const headshots = parseInt(stats.headshots || 0);
                
                const passes = d.passes || {};
                const bpOwned = parseInt(passes.booyah_owned || 0);
                const epOwned = parseInt(passes.elite_owned || 0);
                const totalPasses = bpOwned + epOwned;
                
                const activeSkill = (d.skills || []).find(s => s.is_active) || {};
                const activeName = activeSkill.character || 'المهارة النشطة';
                const hasVBadge = d.has_v_badge;
                const creditScore = parseInt(d.credit_score || 100);

                // --- 1. DETECT ALL STANDOUT OBSERVATIONS DYNAMICALLY ---
                let standouts = [];

                // A. Grandmaster / Apex Rank
                if (brLower.includes('غراند') || brLower.includes('grandmaster') || csLower.includes('غراند') || csLower.includes('grandmaster')) {
                    standouts.push(`👑 <strong>قمة الهرم التنافسي:</strong> الحساب متوج برتبة <span style="color:#fbbf24; font-weight:800;">غراند ماستر (Grandmaster)</span>، وهي أعلى رتبة باللعبة ونخبة النخبة اللي قليل جداً يوصلون لها.`);
                } else if (brLower.includes('ماستر') || brLower.includes('master') || brLower.includes('بطولي') || brLower.includes('heroic')) {
                    standouts.push(`⚔️ <strong>هيبة المحترفين:</strong> رتبة <span style="color:#fbbf24; font-weight:700;">${brTitle || csTitle}</span> تثبت أن اللاعب متمرس وله صولات وجولات في خريطة برمودا.`);
                } else if (lvl >= 60) {
                    standouts.push(`🎮 <strong>خبرة مواسم عالية:</strong> مستوى اللاعب <strong>${lvl}</strong> يعكس ساعات لعب طويلة، حتى لو كانت رتبته الحالية استراحة محارب.`);
                }

                // B. Insane / Standout Headshot Rate
                if (hsNum >= 80) {
                    standouts.push(`🎯 <strong>رقم قياسي خارق:</strong> نسبة الهيدشوت استثنائية جداً (<span style="color:#ef4444; font-weight:800;">${hsNum}%</span> بعدد ${headshots.toLocaleString()} طلقة رأس)! سحب إيم جراحي ودقة تصويب ميكانيكية حاسمة تجعل أي مواجهة معه شبه مستحيلة.`);
                } else if (hsNum >= 40) {
                    standouts.push(`🎯 <strong>قناص متمكن:</strong> نسبة هيدشوت قوية (${hsNum}%) تؤكد ثبات الإيم وسرعة سحب الشاشة للرأس في الاشتباكات المباشرة.`);
                } else if (kills > 500) {
                    standouts.push(`💥 <strong>راشر هجومي:</strong> أسلوب لعب يعتمد على الحسم السريع وكثافة النيران بعدد ${kills.toLocaleString()} كلات.`);
                }

                // C. Massive Likes / Popularity
                if (likes >= 5000) {
                    standouts.push(`🔥 <strong>شعبية طاغية:</strong> يمتلك رصيد إعجابات هائل يتجاوز <span style="color:#f59e0b; font-weight:700;">${likes.toLocaleString()} لايك</span>، مما يعكس تفاعل واسع وشهرة واضحة بين مجتمع اللاعبين.`);
                } else if (likes >= 1500) {
                    standouts.push(`👍 <strong>تفاعل ممتاز:</strong> يحظى بتقدير رفاق المعارك بأكثر من <strong>${likes.toLocaleString()} لايك</strong>.`);
                }

                // D. OG Era (2017-2019)
                if (days > 1800 || (created && (created.includes('2017') || created.includes('2018') || created.includes('2019')))) {
                    const year = created ? created.split('-')[0] : '2019';
                    standouts.push(`⏳ <strong>أصالة وعراقة (OG):</strong> حساب قديم من عام <span style="color:#38bdf8; font-weight:700;">${year}</span> (أكثر من ${days.toLocaleString()} يوم)، عاصر بدايات اللعبة والمواسم الأولى قبل معظم لاعبي الساحة.`);
                }

                // E. Fire Pass / Collector Status
                if (totalPasses >= 10) {
                    standouts.push(`💎 <strong>خزانة سيزونات ثرية:</strong> يمتلك <span style="color:#a855f7; font-weight:700;">${totalPasses} موسم فايرباس</span> مفعل (${bpOwned} Booyah Pass + ${epOwned} Elite Pass القديمة)، ما يعني خزانة مليئة بالنوادر والرقصات النادرة.`);
                }

                // F. V-Badge & Credit
                if (hasVBadge) {
                    standouts.push(`⭐ <strong>شارة V-Badge التوثيقية:</strong> رمز النجومية والمؤثرين المعتمدين لدى فري فاير!`);
                }
                if (creditScore === 100) {
                    standouts.push(`🛡️ <strong>نزاهة مثالية:</strong> سجل سلوك ناصع (100/100) خالي من البلاغات.`);
                }

                // --- 2. MULTI-STYLE NARRATIVE ENGINE ---
                currentReportStyleIndex++;
                const styleMod = currentReportStyleIndex % 3;

                let output = '';
                if (styleMod === 0) {
                    // النمط الحماسي الإمبراطوري
                    output = `🏆 <strong>تقييم الحساب — النمط الحماسي:</strong><br>` +
                        `أهلاً بالمقاتل <strong style="color:#fbbf24;">${name}</strong> (ID: ${uid})! ` +
                        `أمامنا ملف بطولي بمستوى <strong>${lvl}</strong> ومعدل K/D (${kdVal}). ` +
                        standouts.join(' ') +
                        ` حضور هذا الحساب في أي تيم يعطي هيبة وسيطرة تكتيكية ترعب الخصوم قبل الإنزال الجوي! ⚔️🔥`;
                } else if (styleMod === 1) {
                    // النمط التحليلي التكتيكي الدقيق
                    output = `📊 <strong>تقييم الحساب — النمط التحليلي:</strong><br>` +
                        `قراءة البيانات الرقمية للاعب <strong style="color:#fbbf24;">${name}</strong> (#${uid}):<br>` +
                        standouts.map(s => `• ${s}`).join('<br>') +
                        `<br>💡 <strong>الخلاصة الفنية:</strong> الحساب يتمتع بتوازن قتالي ومظهري ممتاز، مع تفوق واضح في المؤشرات الموثقة ودقة الاشتباك.`;
                } else {
                    // نمط رادار المميزات البارزة
                    output = `⚡ <strong>تقييم الحساب — رادار المميزات البارزة:</strong><br>` +
                        `الحساب الخاص باللاعب <strong style="color:#fbbf24;">${name}</strong> يحتوي على نقاط قوة لافتة للنظر:<br>` +
                        standouts.map(s => `✨ ${s}`).join('<br>') +
                        `<br>مجموع هذه الأرقام يصنع بروفايلاً استثنائياً يلفت انتباه أي متابع أو منافس! 🚀`;
                }

                return output;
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

engine_regex = re.compile(r'const FFIntelligenceEngine = \{.*?\};\n', re.DOTALL)
if engine_regex.search(content):
    content = engine_regex.sub(new_intelligence_engine + "\n", content, count=1)
    print("Upgraded FFIntelligenceEngine with procedural multi-style generator!")
else:
    print("Warning: engine_regex not matched!")

with open(path, 'w', encoding='utf-8') as out:
    out.write(content)

print("free_fire_check.html successfully updated!")
