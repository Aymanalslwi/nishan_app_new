# -*- coding: utf-8 -*-
import re

file_path = 'backend/dashboard/templates/dashboard/free_fire_check.html'
with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Update Wishlist CSS for criteria pill and grid
css_target = """.wishlist-grid {"""
new_css = """.ai-criteria-strip {
            display: flex;
            gap: 8px;
            flex-wrap: wrap;
            margin-bottom: 14px;
            padding-bottom: 12px;
            border-bottom: 1px solid rgba(255, 255, 255, 0.08);
        }

        .criteria-pill {
            background: rgba(15, 23, 42, 0.8);
            border: 1px solid rgba(255, 255, 255, 0.12);
            color: #cbd5e1;
            font-size: 11px;
            font-weight: 700;
            padding: 4px 10px;
            border-radius: 8px;
            display: inline-flex;
            align-items: center;
            gap: 4px;
        }

        .wishlist-grid {"""

if """.ai-criteria-strip {""" not in content:
    content = content.replace(css_target, new_css, 1)
    print("Added ai-criteria-strip CSS!")

# 2. Update FFIntelligenceEngine
engine_start = content.find('const FFIntelligenceEngine = {')
engine_end = content.find('// 3. ROAST TONE TOGGLE', engine_start)
assert engine_start != -1 and engine_end != -1, "Engine boundaries not found"

new_engine_code = """const FFIntelligenceEngine = {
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
                const year = created ? created.split('-')[0] : '2019';

                // Cycle through 4 distinct evaluation models
                currentReportModelIndex++;
                const modelChoice = currentReportModelIndex % 4;

                // =======================================================
                // MODEL 0: زاوية الأداء التنافسي والاشتباك (Combat & Aim Scout)
                // =======================================================
                if (modelChoice === 0) {
                    const criteriaHtml = `
                        <div class="ai-criteria-strip">
                            <span class="criteria-pill">🎯 دقة الرأس (${hsNum}%)</span>
                            <span class="criteria-pill">⚔️ معدل K/D (${kdVal})</span>
                            <span class="criteria-pill">🏆 رتبة الباتل رويال (${brTitle || 'نشط'})</span>
                            <span class="criteria-pill">💥 كثافة الضرر</span>
                        </div>
                    `;
                    let notes = [];
                    if (isGm) {
                        notes.push(`بلوغ رتبة <strong>غراند ماستر (${brTitle})</strong> بمستوى ${lvl} يعكس مشاركة نشطة في أعلى تصنيفات السيرفر التنافسية.`);
                    } else if (isHeroic) {
                        notes.push(`الاستقرار في رتبة <strong>${brTitle}</strong> يوضح فهم آليات نقاط الرانك واختيار توقيت الاشتباك بحذر.`);
                    } else {
                        notes.push(`خوض ${games.toLocaleString()} مباراة بمستوى ${lvl} يمنح اللاعب ثباتاً ميدانياً ومعرفة بتضاريس الخرائط.`);
                    }

                    if (hsNum >= 80) {
                        notes.push(`الملاحظة الأبرز في الأرقام هي نسبة طلقات الرأس (<span style="color:#ef4444; font-weight:800;">${hsNum}%</span> بعدد ${headshots.toLocaleString()} رأس)؛ هذا مؤشر غير اعتيادي يعكس إما مهارة سحب شاشة عالية في المسافات القريبة أو أسلوب قنص انتقائي.`);
                    } else if (hsNum >= 40) {
                        notes.push(`نسبة الرأس (${hsNum}%) جيدة ومتسقة، وتساعد في إنهاء الخصوم قبل اكتمال ارتداد السلاح.`);
                    }

                    notes.push(`بمعدل K/D يبلغ (${kdVal}) ومعدل فوز (${winRate}%)، يركز أسلوب اللعب على النزال المباشر أكثر من الاستراتيجيات الدفاعية البحتة.`);
                    return criteriaHtml + `🎯 <strong>نموذج الأداء التنافسي والاشتباك:</strong><br>` + notes.join(' ');
                }

                // =======================================================
                // MODEL 1: زاوية القيمة والاستثمار والنوادر (Collector Rarity Audit)
                // =======================================================
                if (modelChoice === 1) {
                    const criteriaHtml = `
                        <div class="ai-criteria-strip">
                            <span class="criteria-pill">⏳ أقدمية الحساب (${isOg ? 'سيرفر قديم OG' : 'عادي'})</span>
                            <span class="criteria-pill">🎟️ رصيد الفايرباس (${totalPasses} مواسم)</span>
                            <span class="criteria-pill">❤️ رصيد اللايكات (${likes.toLocaleString()})</span>
                            <span class="criteria-pill">🛡️ السلوك الرياضي (100)</span>
                        </div>
                    `;
                    let notes = [];
                    if (isOg) {
                        notes.push(`الحساب يحمل بصمة أقدمية تعود لعام <strong style="color:#38bdf8;">${year}</strong>، ما يجعله من الحسابات القديمة (OG) التي عاصرت بدايات السيرفر.`);
                    }
                    if (totalPasses >= 5) {
                        notes.push(`على صعيد المقتنيات، امتلاك <strong>${totalPasses} مواسم فايرباس</strong> (${bpOwned} بوياه باس + ${epOwned} إيليت باس قديمة) يمنح الخزانة قيمة إضافية بالنظر للقطع التي أصبحت غير متاحة بالمتجر.`);
                    }
                    if (likes >= 3000) {
                        notes.push(`تجاوز حاجز <strong>${likes.toLocaleString()} إعجاب</strong> مع سجل نظيف (100/100) يعكس تفاعلاً مجتمعياً مستمراً.`);
                    }
                    notes.push(`ملف مقتنيات يجمع بين الأقدمية الزمنية والتراكم التدريجي بدون مبالغة.`);
                    return criteriaHtml + `💎 <strong>نموذج القيمة والنوادر التراكمية:</strong><br>` + notes.join(' ');
                }

                // =======================================================
                // MODEL 2: زاوية التكتيك وبناء السكواد (Tactical Squad Role)
                // =======================================================
                if (modelChoice === 2) {
                    const criteriaHtml = `
                        <div class="ai-criteria-strip">
                            <span class="criteria-pill">🛡️ الدور التكتيكي (مهاجم متقدم)</span>
                            <span class="criteria-pill">💥 إجمالي الضرر (${damage.toLocaleString()})</span>
                            <span class="criteria-pill">🤝 مباريات السكواد (${games.toLocaleString()})</span>
                            <span class="criteria-pill">⚡ نزالات 1v1</span>
                        </div>
                    `;
                    let notes = [];
                    notes.push(`قراءة البيانات التراكمية (${games.toLocaleString()} مباراة سكواد، ${kills.toLocaleString()} قتيل، وضرر إجمالي ${damage.toLocaleString()}) تضع اللاعب في دور <strong>المهاجم المتقدم (Entry Fragger)</strong>.`);
                    notes.push(`ارتفاع حجم الضرر بالنسبة لعدد المباريات يشير لمسؤوليته عن افتتاح الاشتباكات وإلحاق الأذى الأولي بدفاع الخصوم.`);
                    if (hsNum >= 60) {
                        notes.push(`القدرة على توجيه طلقات الرأس في المواجهات الفردية تمنحه ميزة حسم لحظية.`);
                    }
                    notes.push(`العنصر الأهم لهذا النمط هو التنسيق المستمر مع السكواد لتجنب العزل عند اقتحام المواقع المحمية.`);
                    return criteriaHtml + `⚔️ <strong>نموذج التكتيك ودور السكواد:</strong><br>` + notes.join(' ');
                }

                // =======================================================
                // MODEL 3: التقرير الرياضي المتزن (Scout Evaluation Report)
                // =======================================================
                const criteriaHtml = `
                    <div class="ai-criteria-strip">
                        <span class="criteria-pill">📊 ثبات الأداء العام</span>
                        <span class="criteria-pill">🎮 الجاهزية للرومات</span>
                        <span class="criteria-pill">⚖️ التوازن الفني</span>
                        <span class="criteria-pill">🛡️ نزاهة الحساب</span>
                    </div>
                `;
                let notes = [];
                notes.push(`تقييم موضوعي ومباشر للحساب (#${uid}):`);
                if (isGm) notes.push(`رتبة الغراند ماستر (${brTitle}) تشهد على جاهزية تنافسية عالية.`);
                notes.push(`الأرقام متوازنة؛ نسبة رأس واضحة (${hsNum}%)، ومعدل قتل (${kdVal})، مع نقاط سلوك مكتملة.`);
                notes.push(`الحساب يعطي انطباعاً عملياً عن لاعب متمرس في السيرفر دون إطراء مصطنع أو تهويل.`);
                return criteriaHtml + `⚖️ <strong>التقرير الرياضي المتزن (Scout Report):</strong><br>` + notes.join(' ');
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
        };

        """

content = content[:engine_start] + new_engine_code + content[engine_end:]
print("Updated FFIntelligenceEngine with dynamic criteria pills and models!")

# 3. Update Wishlist Rendering JS and add filterWishlist
wish_js_start = content.find('// 6. Wishlist Items')
wish_js_end = content.find('// 7. Passes & History', wish_js_start)
assert wish_js_start != -1 and wish_js_end != -1, "Wishlist JS boundaries not found"

new_wish_js = """// 6. Wishlist Items
            currentLoadedWishlistData = data.wishlist || [];
            renderWishlistSection(currentLoadedWishlistData);

            """

# Also append the wishlist helper functions before the end of script
wish_helpers = """
        // Wishlist Filtering & Rendering Logic
        let currentLoadedWishlistData = [];
        let currentWishlistFilter = 'all';

        function categorizeWishItem(cat) {
            const c = (cat || '').toLowerCase();
            if (c.includes('سلاح')) return 'weapon';
            if (c.includes('قميص') || c.includes('سترة') || c.includes('بنطال') || c.includes('سروال') || c.includes('رأس') || c.includes('شعر') || c.includes('ملابس') || c.includes('حذاء') || c.includes('قناع')) return 'clothing';
            if (c.includes('رقصة') || c.includes('حركة')) return 'emote';
            return 'other';
        }

        function renderWishlistSection(items) {
            const wishGrid = document.getElementById('wishlistGrid');
            const wishCount = document.getElementById('wishlistCount');
            const emptyState = document.getElementById('wishlistEmptyState');
            
            if (!items || items.length === 0) {
                if (wishCount) wishCount.innerText = '0 عناصر';
                if (document.getElementById('wishlistSection')) document.getElementById('wishlistSection').style.display = 'block';
                if (wishGrid) wishGrid.innerHTML = '';
                if (emptyState) emptyState.style.display = 'block';
                return;
            }

            if (wishCount) wishCount.innerText = items.length + ' عناصر';
            if (document.getElementById('wishlistSection')) document.getElementById('wishlistSection').style.display = 'block';

            // Calculate category counts
            let counts = { all: items.length, weapon: 0, clothing: 0, emote: 0, other: 0 };
            items.forEach(w => {
                const group = categorizeWishItem(w.category);
                counts[group] = (counts[group] || 0) + 1;
            });

            if (document.getElementById('wishCountAll')) document.getElementById('wishCountAll').innerText = counts.all;
            if (document.getElementById('wishCountWeapon')) document.getElementById('wishCountWeapon').innerText = counts.weapon;
            if (document.getElementById('wishCountClothing')) document.getElementById('wishCountClothing').innerText = counts.clothing;
            if (document.getElementById('wishCountEmote')) document.getElementById('wishCountEmote').innerText = counts.emote;
            if (document.getElementById('wishCountOther')) document.getElementById('wishCountOther').innerText = counts.other;

            // Apply current filter
            filterWishlist(currentWishlistFilter, true);
        }

        function filterWishlist(filterType, skipClassToggle) {
            currentWishlistFilter = filterType;
            
            // Toggle active pill
            if (!skipClassToggle) {
                document.querySelectorAll('.wish-filter-pill').forEach(btn => {
                    btn.classList.toggle('active', btn.getAttribute('data-filter') === filterType);
                });
            }

            const wishGrid = document.getElementById('wishlistGrid');
            const emptyState = document.getElementById('wishlistEmptyState');
            if (!wishGrid) return;

            const filtered = (filterType === 'all') 
                ? currentLoadedWishlistData 
                : currentLoadedWishlistData.filter(w => categorizeWishItem(w.category) === filterType);

            if (filtered.length === 0) {
                wishGrid.innerHTML = '';
                if (emptyState) emptyState.style.display = 'block';
                return;
            }

            if (emptyState) emptyState.style.display = 'none';
            wishGrid.innerHTML = filtered.map(w => {
                const releaseText = w.release_date || '-';
                const catGroup = categorizeWishItem(w.category);
                let tagColor = '#94a3b8';
                if (catGroup === 'weapon') tagColor = '#f59e0b';
                else if (catGroup === 'clothing') tagColor = '#38bdf8';
                else if (catGroup === 'emote') tagColor = '#ec4899';
                
                return `
                    <div class="wish-card" data-category="${catGroup}">
                        <img src="${w.image_url}" alt="${w.category}" class="wish-img" loading="lazy" onerror="handleWishlistError(this, '${w.category}', '${releaseText}')">
                        <span class="wish-cat" style="color: ${tagColor}; font-weight: 700;">${w.category}</span>
                        <span class="wish-date">${releaseText}</span>
                    </div>
                `;
            }).join('');
        }
"""

content = content[:wish_js_start] + new_wish_js + content[wish_js_end:]

# Insert wish_helpers before </script>
pos_script_end = content.rfind('</script>')
content = content[:pos_script_end] + wish_helpers + "\n    " + content[pos_script_end:]

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)

print("Updated Wishlist JS and helper functions successfully!")
