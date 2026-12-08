import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Ensure tail is clean (no orphaned tags after </html>)
idx_html = content.find('</html>')
if idx_html != -1:
    content = content[:idx_html + len('</html>')]
print("Tail cleaned.")

# 2. Check if passesSection is already inside resultContainer
if 'id="standalonePassesCard"' not in content:
    clean_passes_html = """
                <!-- =======================================================
                     LAYER 4: سجل تصاريح الفايرباس (FIRE PASSES & SEASONS)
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
                    <div id="passesSection">
                        <!-- Passes Metrics Strip -->
                        <div class="passes-metrics-strip">
                            <div class="pass-metric-col">
                                <span class="pass-metric-label">المواسم الممتلكة</span>
                                <strong id="passCountOwned">0 مواسم</strong>
                            </div>
                            <div class="pass-metric-col">
                                <span class="pass-metric-label">المواسم غير المفتوحة</span>
                                <strong id="passCountUnowned">0 مواسم</strong>
                            </div>
                            <div class="pass-metric-col">
                                <span class="pass-metric-label">نسبة امتلاك الباس</span>
                                <strong id="passActivationRate">0%</strong>
                            </div>
                        </div>

                        <!-- Current Pass Banner -->
                        <div class="current-pass-banner">
                            <div class="pass-badge-wrap">
                                <img id="currentPassImg" src="" alt="Pass" class="pass-badge-img"
                                    onerror="this.src='https://img.icons8.com/color/96/badge.png';">
                            </div>
                            <div class="pass-meta-info">
                                <div>شارات الموسم الحالي (Current Badges):</div>
                                <div class="pass-badges-count"><span id="currentPassBadges">0</span> <span style="font-size: 14px; font-weight: 600; color: #94a3b8;">شارة</span></div>
                            </div>
                            <div class="pass-status-tag" id="currentPassStatus">تصريح مجاني</div>
                        </div>

                        <!-- Booyah Passes History -->
                        <div id="booyahPassesBlock" style="margin-top: 20px;">
                            <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px;">
                                <div style="font-size: 14px; font-weight: 800; color: #ffd700;">سجل مواسم Booyah Pass الحديثة:</div>
                                <div style="font-size: 12px; color: #cbd5e1; font-weight: 700;" id="booyahPassCounts">0 مواسم</div>
                            </div>
                            <div class="passes-full-grid" id="booyahPassList"></div>
                        </div>

                        <!-- Elite Passes History -->
                        <div id="elitePassesBlock" style="margin-top: 24px;">
                            <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 12px;">
                                <div style="font-size: 14px; font-weight: 800; color: #ec4899;">سجل مواسم Elite Pass النادرة:</div>
                                <div style="font-size: 12px; color: #cbd5e1; font-weight: 700;" id="elitePassCounts">0 مواسم</div>
                            </div>
                            <div class="passes-full-grid" id="elitePassList"></div>
                        </div>
                    </div>
                </div>

                <!-- =======================================================
                     LAYER 5: قائمة أمنيات اللاعب (WISHLIST ITEMS)
                ======================================================= -->
                <div class="layer-section-header" style="margin-top: 28px;">
                    <div class="layer-section-title">
                        <svg viewBox="0 0 24 24" width="20" height="20" fill="currentColor" color="#ec4899">
                            <path d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z" />
                        </svg>
                        <span>قائمة أمنيات اللاعب (Wishlist Items)</span>
                    </div>
                    <span class="badge-count" id="wishlistCount" style="background: rgba(236, 72, 153, 0.15); color: #f472b6; border: 1px solid rgba(236, 72, 153, 0.3); padding: 4px 10px; border-radius: 20px; font-size: 12px; font-weight: 700;">0 عناصر</span>
                </div>

                <div class="profile-card" id="standaloneWishlistCard" style="margin-bottom: 24px; padding: 22px;">
                    <div id="wishlistSection">
                        <div class="wishlist-grid" id="wishlistGrid"></div>
                    </div>
                </div>
"""
    # Insert right before <!-- CTA Banner -->
    cta_marker = '<!-- CTA Banner -->'
    cta_pos = content.find(cta_marker)
    if cta_pos != -1:
        content = content[:cta_pos] + clean_passes_html + "\n\n                " + content[cta_pos:]
        print("Successfully inserted Passes and Wishlist before CTA Banner inside container!")
    else:
        print("Warning: cta_marker not found!")

# 3. Update the 4-model evaluation engine in JS
multi_model_js = """        let currentReportModelIndex = 0;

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

engine_regex = re.compile(r'let currentReportStyleIndex[\s\S]*?const FFIntelligenceEngine = \{[\s\S]*?\};\n', re.DOTALL)
if engine_regex.search(content):
    content = engine_regex.sub(multi_model_js + "\n", content, count=1)
    print("Updated FFIntelligenceEngine with 4 distinct evaluation models!")
else:
    # fallback search
    engine_start = content.find('const FFIntelligenceEngine = {')
    engine_end = content.find('// 3. ROAST TONE TOGGLE', engine_start)
    if engine_start != -1 and engine_end != -1:
        content = content[:engine_start] + multi_model_js + "\n\n        " + content[engine_end:]
        print("Updated FFIntelligenceEngine via fallback position!")

with open(path, 'w', encoding='utf-8') as out:
    out.write(content)
print("Updated free_fire_check.html successfully.")
