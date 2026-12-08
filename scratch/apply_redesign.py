# -*- coding: utf-8 -*-
import re

file_path = 'backend/dashboard/templates/dashboard/free_fire_check.html'
with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Update Title & Meta
old_title_meta = '''    <title>فحص آيدي فري فاير - استعلام حساب Free Fire الشامل | نيشان</title>
    <meta name="description"
        content="أداة فحص معرّف فري فاير (Free Fire UID Inspector) الاحترافية. اطلع على الرتب الرسمية، التجهيزات والمهارات، قائمة الأمنيات، إحصائيات المعارك، الفايرباس، وعمر الحساب.">'''

new_title_meta = '''    <title>نيشان — محلل حسابات Free Fire | تقرير استخبارات الحساب والأداء التنافسي</title>
    <meta name="description"
        content="أداة مجتمعية مستقلة من نيشان لتحليل حسابات فري فاير (Free Fire Account Analyzer). استخرج تقرير استخبارات الحساب: الرتب التنافسية، تقييم اللبس، تناغم المهارات، وعمر الحساب.">'''

assert old_title_meta in content, "old_title_meta not found"
content = content.replace(old_title_meta, new_title_meta, 1)

# 2. Add CSS for 3-Layer Architecture & Disclaimer
css_target = '''.mode-tabs-container {'''
new_css = '''        /* =======================================================
           3-LAYER ARCHITECTURE & COMMUNITY STYLES
        ======================================================= */
        .layer-badge {
            display: inline-flex;
            align-items: center;
            gap: 6px;
            padding: 4px 10px;
            font-size: 11px;
            font-weight: 800;
            border-radius: 20px;
            letter-spacing: 0.3px;
        }
        .layer-badge.verified {
            background: rgba(16, 185, 129, 0.12);
            border: 1px solid rgba(16, 185, 129, 0.35);
            color: #34d399;
        }
        .layer-badge.ai {
            background: rgba(168, 85, 247, 0.12);
            border: 1px solid rgba(168, 85, 247, 0.35);
            color: #c084fc;
        }
        .layer-badge.community {
            background: rgba(56, 189, 248, 0.12);
            border: 1px solid rgba(56, 189, 248, 0.3);
            color: #38bdf8;
        }
        .layer-section-header {
            display: flex;
            align-items: center;
            justify-content: space-between;
            margin: 28px 0 16px;
            padding-bottom: 8px;
            border-bottom: 1px solid rgba(255, 255, 255, 0.08);
            flex-wrap: wrap;
            gap: 10px;
        }
        .layer-section-title {
            display: flex;
            align-items: center;
            gap: 10px;
            font-size: 17px;
            font-weight: 800;
            color: #fff;
        }

        /* Layer 1: Fast Verdict Highlights */
        .fast-verdict-grid {
            display: grid;
            grid-template-columns: repeat(auto-fit, minmax(260px, 1fr));
            gap: 14px;
            margin-top: 16px;
        }
        .fast-verdict-card {
            background: rgba(8, 26, 62, 0.7);
            border: 1px solid rgba(255, 255, 255, 0.08);
            border-radius: 14px;
            padding: 16px;
            position: relative;
            transition: all 0.25s ease;
        }
        .fast-verdict-card:hover {
            border-color: rgba(255, 215, 0, 0.3);
            transform: translateY(-2px);
        }

        /* Layer 3: Tabs Navigation */
        .intel-tabs-nav {
            display: flex;
            gap: 10px;
            margin: 18px 0 20px;
            overflow-x: auto;
            padding: 4px 2px 10px;
            scrollbar-width: thin;
            border-bottom: 1px solid rgba(255, 255, 255, 0.08);
        }
        .intel-tab-btn {
            background: rgba(5, 19, 45, 0.75);
            border: 1px solid rgba(255, 255, 255, 0.1);
            border-radius: 12px;
            color: #94a3b8;
            padding: 10px 18px;
            font-size: 14px;
            font-weight: 700;
            cursor: pointer;
            display: flex;
            align-items: center;
            gap: 8px;
            white-space: nowrap;
            transition: all 0.2s ease;
            box-shadow: 0 4px 12px rgba(0, 0, 0, 0.2);
        }
        .intel-tab-btn:hover {
            color: #fff;
            border-color: rgba(255, 215, 0, 0.4);
            background: rgba(8, 26, 62, 0.95);
        }
        .intel-tab-btn.active {
            background: linear-gradient(135deg, rgba(255, 215, 0, 0.18) 0%, rgba(255, 87, 34, 0.14) 100%);
            border-color: #ffd700;
            color: #ffd700;
            box-shadow: 0 4px 18px rgba(255, 215, 0, 0.25);
        }
        .intel-tab-panel {
            display: none;
            animation: fadeIn 0.3s ease forwards;
        }
        .intel-tab-panel.active {
            display: block;
        }
        @keyframes fadeIn {
            from { opacity: 0; transform: translateY(6px); }
            to { opacity: 1; transform: translateY(0); }
        }

        /* Community Disclaimer Box */
        .legal-disclaimer-box {
            background: rgba(15, 23, 42, 0.6);
            border: 1px solid rgba(255, 255, 255, 0.06);
            border-radius: 12px;
            padding: 14px 18px;
            margin-top: 24px;
            text-align: center;
            font-size: 12px;
            color: #94a3b8;
            line-height: 1.7;
        }

        .mode-tabs-container {'''

assert css_target in content, "css_target not found"
content = content.replace(css_target, new_css, 1)

# 3. Update Tool Header
old_tool_header = '''        <div class="tool-header">
            <div class="game-badge">
                <svg viewBox="0 0 24 24" width="16" height="16" fill="currentColor">
                    <path d="M12 2l2.4 7.4h7.6l-6.2 4.5 2.4 7.4-6.2-4.5-6.2 4.5 2.4-7.4-6.2-4.5h7.6z" />
                </svg>
                <span>أداة فحص فري فاير الرسمية الاحترافية</span>
            </div>
            <h1>فحص واستعلام حساب Free Fire الشامل</h1>
            <p>أدخل معرّف اللاعب (Player UID) لاستخراج الرتب التنافسية بأشكال اللعبة الرسمية، التجهيزات والمهارات، قائمة
                الأمنيات، إحصائيات المعارك، الفايرباس، وعمر الحساب.</p>
        </div>'''

new_tool_header = '''        <div class="tool-header">
            <div class="game-badge layer-badge community">
                <svg viewBox="0 0 24 24" width="16" height="16" fill="currentColor">
                    <path d="M12 2l2.4 7.4h7.6l-6.2 4.5 2.4 7.4-6.2-4.5-6.2 4.5 2.4-7.4-6.2-4.5h7.6z" />
                </svg>
                <span>أداة مجتمعية مستقلة لتحليل الحسابات (غير تابعة لشركة Garena)</span>
            </div>
            <h1>نيشان — محلل حسابات Free Fire</h1>
            <p>أدخل معرّف اللاعب (Player UID) لاستخراج تقرير استخبارات الحساب المعتمد: الرتب التنافسية، تقييم اللبس، تناغم المهارات، وعمر الحساب الشامل.</p>
        </div>'''

assert old_tool_header in content, "old_tool_header not found"
content = content.replace(old_tool_header, new_tool_header, 1)

# 4. Remove 'رسمي' from compare progress step
old_cmp_step = '''<span>1. جاري استدعاء بيانات اللاعبين من السيرفرات الرسمية...</span>'''
new_cmp_step = '''<span>1. جاري استدعاء بيانات اللاعبين من سيرفرات اللعبة المعتمدة...</span>'''
content = content.replace(old_cmp_step, new_cmp_step, 1)

# 5. Remove 'رسمي' from V-badge tooltip
old_vbadge = '''title="شارة الشراكة والاستريمر الرسمية المعتمدة (V-Badge)"'''
new_vbadge = '''title="شارة صانع المحتوى الموثق (V-Badge)"'''
content = content.replace(old_vbadge, new_vbadge, 1)

# 6. Reorganize Profile Card into 3-Layer Structure
# Find start of profile-card interior up to CTA Banner
profile_inner_start = '''                <!-- AI Intelligence & Savage Roast Hub -->'''
assert profile_inner_start in content, "profile_inner_start not found"

profile_inner_end = '''                <!-- CTA Banner -->'''
assert profile_inner_end in content, "profile_inner_end not found"

# Extract between profile_inner_start and profile_inner_end
idx_start = content.index(profile_inner_start)
idx_end = content.index(profile_inner_end)

# We will construct the complete 3-Layer HTML
three_layer_html = '''                <!-- =======================================================
                     LAYER 1: الحكم السريع وملخص الهوية (TOP QUICK VERDICT)
                ======================================================= -->
                <div class="ai-hub-container" id="aiHubContainer">
                    <!-- Layer 1 Header: Dynamic AI Title & Tone Switcher -->
                    <div class="ai-title-wrap">
                        <div style="display: flex; align-items: center; gap: 8px; flex-wrap: wrap;">
                            <div class="ai-title-badge" id="aiTitleBadge">
                                <span>⚡</span>
                                <span id="aiDynamicTitleText">جاري توليد لقب المقاتل بالذكاء الاصطناعي...</span>
                            </div>
                            <span class="layer-badge ai">تحليل الذكاء الاصطناعي التقديري</span>
                        </div>
                        <div style="display: flex; gap: 8px; align-items: center;">
                            <button type="button" class="ai-tone-btn" id="aiToneBtn" onclick="toggleRoastTone()">
                                <span id="aiToneIcon">📊</span>
                                <span id="aiToneLabel">التقييم الشامل للحساب</span>
                            </button>
                        </div>
                    </div>

                    <!-- Evaluation & Tactical Review Text -->
                    <div class="ai-roast-box" id="aiRoastBox">
                        <div id="aiRoastText">جاري استخراج التقييم الشامل للحساب بواسطة الذكاء الاصطناعي...</div>
                        <div class="account-status-badge" id="aiStatusNoteWrap" style="display: none; margin-top: 10px; font-size: 12px; color: #38bdf8; background: rgba(56, 189, 248, 0.1); padding: 6px 12px; border-radius: 8px; border: 1px solid rgba(56, 189, 248, 0.25);">
                            <span>📌 </span><span id="aiStatusNoteText"></span>
                        </div>
                    </div>

                    <!-- Fast Verdict Core Highlights Grid (3 Core Pillars) -->
                    <div class="fast-verdict-grid">
                        <!-- 1. Drip / Fashion Check (Dynamic Rating) -->
                        <div class="fast-verdict-card">
                            <div class="intel-card-header">
                                <div class="intel-card-title">
                                    <span>👔</span>
                                    <span>تقييم الكشخة واللبس (Drip)</span>
                                </div>
                                <div class="intel-score-badge" id="dripScoreVal">--%</div>
                            </div>
                            <div class="stat-subtext" id="dripRankTitle" style="color: #ffd700; font-weight: 800;">كشخة اللوبي</div>
                            <div class="drip-quote-text" id="dripQuoteText">جاري فحص تناسق السكنات وتفاصيل القطع...</div>
                        </div>

                        <!-- 2. Aura & Flex Meter -->
                        <div class="fast-verdict-card">
                            <div class="intel-card-header">
                                <div class="intel-card-title">
                                    <span>👑</span>
                                    <span>مقياس الأورا والهيبة (Aura)</span>
                                </div>
                                <div class="intel-score-badge" style="color: #ffd700;" id="auraScoreVal">+5,000</div>
                            </div>
                            <div class="stat-subtext" id="auraRankTitle">هيبة أسطورية</div>
                            <div class="aura-chips-wrap" id="auraChipsWrap">
                                <span class="aura-chip">+1000 حساب نشط</span>
                            </div>
                        </div>

                        <!-- 3. Gamer MBTI Archetype -->
                        <div class="fast-verdict-card">
                            <div class="intel-card-header">
                                <div class="intel-card-title">
                                    <span>🧬</span>
                                    <span>النمط القتالي (Combat MBTI)</span>
                                </div>
                                <div class="intel-score-badge" style="color: #38bdf8;" id="mbtiCode">LW-99</div>
                            </div>
                            <div class="mbti-title" id="mbtiTitle">الذئب المنفرد (Lone Wolf)</div>
                            <div class="mbti-weapon" id="mbtiWeapon">السلاح المفضل: MP40 / Shotgun</div>
                        </div>
                    </div>

                    <!-- Daily Actions Strip (Zodiac, Roulette & Share) -->
                    <div class="daily-actions-strip">
                        <div class="daily-info-col">
                            <div class="daily-info-item">
                                <span>🎯 سلاح الحظ اليوم:</span>
                                <strong id="dailyLuckyWeapon">MP40 كوبرا</strong>
                            </div>
                            <div class="daily-info-item">
                                <span>📍 مهبط الحظ:</span>
                                <strong id="dailyDropZone">بيك (Peak)</strong>
                            </div>
                            <div class="daily-info-item">
                                <span>💡 نصيحة اليوم:</span>
                                <span id="dailyTipText" style="color: #cbd5e1;">ثبّت الإيم على الرأس من أول رصاصة.</span>
                            </div>
                        </div>
                        <div style="display: flex; gap: 8px; flex-wrap: wrap;">
                            <button type="button" class="btn-roulette-spin" onclick="spinCrazyChallenge()">
                                <span>🎡</span>
                                <span>عجلة التحديات</span>
                            </button>
                            <button type="button" class="btn-share-vip" onclick="copyVipBragText()">
                                <span>📋</span>
                                <span>مشاركة تقرير البطاقة</span>
                            </button>
                        </div>
                    </div>
                </div>

                <!-- =======================================================
                     LAYER 2: المؤشرات الحيوية الموثقة (CORE VERIFIED METRICS)
                ======================================================= -->
                <div class="layer-section-header">
                    <div class="layer-section-title">
                        <svg viewBox="0 0 24 24" width="20" height="20" fill="currentColor" color="#ffd700">
                            <polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2" />
                        </svg>
                        <span>الرتب التنافسية المعتمدة (Competitive Ranks)</span>
                    </div>
                    <span class="layer-badge verified">✓ بيانات لعب موثقة</span>
                </div>

                <div class="ranks-grid">
                    <!-- Battle Royale Rank Card -->
                    <div class="rank-card br">
                        <div class="rank-badge-wrap">
                            <img id="resBrRankImg"
                                src="https://www.freefiremania.com.br/images/patentes/br/B1-280x280.png" alt="BR Rank"
                                class="official-rank-img"
                                onerror="this.onerror=null; this.src='https://www.freefiremania.com.br/images/patentes/br/B1-280x280.png';">
                        </div>
                        <div class="rank-info-content">
                            <h4>باتل رويال (Battle Royale)</h4>
                            <div class="rank-tier-name" id="resBrRankTitle">برونزي I (Bronze)</div>
                            <div class="rank-meta-row">
                                <span>النقاط الحالية: <strong id="resBrPoints">0</strong></span>
                                <span>أعلى رتبة: <strong id="resBrMaxRank">-</strong></span>
                            </div>
                        </div>
                    </div>

                    <!-- Clash Squad Rank Card -->
                    <div class="rank-card cs">
                        <div class="rank-badge-wrap">
                            <img id="resCsRankImg"
                                src="https://www.freefiremania.com.br/images/patentes/cs/B1-280x280.png" alt="CS Rank"
                                class="official-rank-img"
                                onerror="this.onerror=null; this.src='https://www.freefiremania.com.br/images/patentes/cs/B1-280x280.png';">
                        </div>
                        <div class="rank-info-content">
                            <h4>كلاش سكواد (Clash Squad)</h4>
                            <div class="rank-tier-name" id="resCsRankTitle">برونزي I (Bronze)</div>
                            <div class="rank-meta-row">
                                <span>النجوم / النقاط: <strong id="resCsPoints">0</strong></span>
                                <span>أعلى رتبة: <strong id="resCsMaxRank">-</strong></span>
                            </div>
                        </div>
                    </div>
                </div>

                <!-- Vital Stats Grid -->
                <div class="layer-section-header" style="margin-top: 20px;">
                    <div class="layer-section-title">
                        <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" color="#60a5fa">
                            <circle cx="12" cy="12" r="10" />
                            <path d="M12 6v6l4 2" />
                        </svg>
                        <span>مؤشرات الحساب الحيوية والأقدمية</span>
                    </div>
                    <span class="layer-badge verified">✓ سجل اللعبة الفعلي</span>
                </div>

                <div class="stats-grid">
                    <div class="stat-card">
                        <div class="stat-label">
                            <svg viewBox="0 0 24 24" width="16" height="16" fill="currentColor" color="#ffd700">
                                <polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2" />
                            </svg>
                            <span>المستوى (Level)</span>
                        </div>
                        <div class="stat-val gold" id="resLevel">62</div>
                        <div class="stat-subtext" id="resExpText">خبرة: -</div>
                    </div>

                    <div class="stat-card">
                        <div class="stat-label">
                            <svg viewBox="0 0 24 24" width="16" height="16" fill="currentColor" color="#f87171">
                                <path d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z" />
                            </svg>
                            <span>عدد الإعجابات (Likes)</span>
                        </div>
                        <div class="stat-val red" id="resLikes">8,956</div>
                        <div class="stat-subtext">إعجاب الحساب</div>
                    </div>

                    <div class="stat-card">
                        <div class="stat-label">
                            <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" color="#60a5fa">
                                <circle cx="12" cy="12" r="10" />
                                <line x1="2" y1="12" x2="22" y2="12" />
                                <path d="M12 2a15.3 15.3 0 0 1 4 10 15.3 15.3 0 0 1-4 10 15.3 15.3 0 0 1-4-10 15.3 15.3 0 0 1 4-10z" />
                            </svg>
                            <span>السيرفر والمنطقة</span>
                        </div>
                        <div class="stat-val" style="font-size: 15px;" id="resRegion">الشرق الأوسط (ME)</div>
                        <div class="stat-subtext" id="resRegionCode">Region: ME</div>
                    </div>

                    <div class="stat-card">
                        <div class="stat-label">
                            <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" color="#a78bfa">
                                <rect x="3" y="4" width="18" height="18" rx="2" ry="2" />
                                <line x1="16" y1="2" x2="16" y2="6" />
                                <line x1="8" y1="2" x2="8" y2="6" />
                                <line x1="3" y1="10" x2="21" y2="10" />
                            </svg>
                            <span>عمر الحساب الدقيق</span>
                        </div>
                        <div class="stat-val cyan" style="font-size: 14px;" id="resAccountAge">5 سنوات و 9 أشهر</div>
                        <div class="stat-subtext" id="resCreatedDate">أنشئ في: 2020-11-22</div>
                    </div>

                    <div class="stat-card">
                        <div class="stat-label">
                            <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" color="#38bdf8">
                                <circle cx="12" cy="12" r="10" />
                                <polyline points="12 6 12 12 16 14" />
                            </svg>
                            <span>آخر تسجيل دخول</span>
                        </div>
                        <div class="stat-val" style="font-size: 13px;" id="resLastLogin">-</div>
                        <div class="stat-subtext">نشاط الحساب</div>
                    </div>

                    <div class="stat-card">
                        <div class="stat-label">
                            <svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="2" color="#10b981">
                                <path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z" />
                                <polyline points="9 12 11 14 15 10" />
                            </svg>
                            <span>نقاط النزاهة والسلوك</span>
                        </div>
                        <div class="stat-val" style="color: #10b981;" id="resCreditScore">100 / 100</div>
                        <div class="stat-subtext">سلوك ممتاز ونظيف</div>
                    </div>
                </div>

                <!-- =======================================================
                     LAYER 3: التقرير الاستخباراتي المعمق (TABBED DEEP INTEL)
                ======================================================= -->
                <div class="layer-section-header" style="margin-top: 32px;">
                    <div class="layer-section-title">
                        <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" color="#c084fc">
                            <path d="M4 19.5A2.5 2.5 0 0 1 6.5 17H20" />
                            <path d="M6.5 2H20v20H6.5A2.5 2.5 0 0 1 4 19.5v-15A2.5 2.5 0 0 1 6.5 2z" />
                        </svg>
                        <span>التقرير الاستخباراتي المعمق (Deep Intelligence Dossier)</span>
                    </div>
                    <span class="layer-badge ai">تفاصيل قابلة للتصفح 📂</span>
                </div>

                <!-- 5 Tab Navigation -->
                <div class="intel-tabs-nav" id="intelTabsNav">
                    <button type="button" class="intel-tab-btn active" id="tabBtn_wardrobe" onclick="switchIntelTab('wardrobe')">
                        <span>🥋</span>
                        <span>المظهر والتجهيزات</span>
                    </button>
                    <button type="button" class="intel-tab-btn" id="tabBtn_tactics" onclick="switchIntelTab('tactics')">
                        <span>⚔️</span>
                        <span>المهارات والتكتيك</span>
                    </button>
                    <button type="button" class="intel-tab-btn" id="tabBtn_combat" onclick="switchIntelTab('combat')">
                        <span>📈</span>
                        <span>إحصائيات المعارك</span>
                    </button>
                    <button type="button" class="intel-tab-btn" id="tabBtn_seasons" onclick="switchIntelTab('seasons')">
                        <span>🎖️</span>
                        <span>المواسم والفايرباس</span>
                    </button>
                    <button type="button" class="intel-tab-btn" id="tabBtn_guild" onclick="switchIntelTab('guild')">
                        <span>🛡️</span>
                        <span>النقابة والحيوان الأليف</span>
                    </button>
                </div>

                <!-- Tab Panel 1: Wardrobe & Outfits -->
                <div class="intel-tab-panel active" id="panel_wardrobe">
                    <div class="hero-wardrobe-showcase">
                        <!-- Main Hero Character Card -->
                        <div class="hero-pedestal-card">
                            <div class="hero-pedestal-tag">بطل المعركة الرئيسي ⚡</div>
                            <div class="hero-pedestal-avatar-wrap">
                                <img id="charHeroImg" src="" alt="Main Character" class="hero-pedestal-img"
                                    onerror="this.onerror=null; this.src='https://www.freefiremania.com.br/images/personagem/alok-pequena.png';">
                            </div>
                            <h3 id="charHeroName" class="hero-pedestal-name">شخصية فري فاير</h3>
                            <div class="hero-pedestal-id" id="charHeroId">#Avatar</div>
                        </div>

                        <!-- Equipped Wardrobe & Outfits (5 standard slots) -->
                        <div class="wardrobe-panel">
                            <div class="wardrobe-header">
                                <div class="wardrobe-title">
                                    <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor"
                                        stroke-width="2" color="#f59e0b">
                                        <path d="M20.38 3.46L16 2a4 4 0 01-8 0L3.62 3.46a2 2 0 00-1.34 2.23l.58 3.47a1 1 0 00.99.84H6v10c0 1.1.9 2 2 2h8a2 2 0 002-2V10h2.15a1 1 0 00.99-.84l.58-3.47a2 2 0 00-1.34-2.23z" />
                                    </svg>
                                    <span>قطع المظهر والملابس المجهزة (Equipped Outfits)</span>
                                </div>
                                <span class="badge-count" id="clothesCount">5 قطع</span>
                            </div>
                            <div class="wardrobe-slots-grid" id="wardrobeSlotsGrid">
                                <!-- Populated dynamically -->
                            </div>
                        </div>
                    </div>

                    <!-- Equipped Items: Weapons & Backpack -->
                    <div class="loadout-container" id="loadoutGrid" style="margin-top: 16px;">
                        <!-- Populated dynamically -->
                    </div>
                </div>

                <!-- Tab Panel 2: Tactics & Skills -->
                <div class="intel-tab-panel" id="panel_tactics">
                    <div class="fast-verdict-grid" style="margin-top: 0;">
                        <!-- Tryhard vs Camper Meter -->
                        <div class="intel-card">
                            <div class="intel-card-header">
                                <div class="intel-card-title">
                                    <span>🎯</span>
                                    <span>الحرق والرش vs الكمبرة</span>
                                </div>
                                <div class="intel-score-badge" style="color: #f87171;" id="tryhardDominance">حراق 🔥</div>
                            </div>
                            <div class="tryhard-dual-bar">
                                <div class="bar-tryhard-part" id="barTryhardPart" style="width: 50%;"></div>
                                <div class="bar-camper-part" id="barCamperPart" style="width: 50%;"></div>
                            </div>
                            <div class="dual-bar-legend">
                                <span class="legend-fire" id="tryhardPercentText">50% حرق واقتحام</span>
                                <span class="legend-camp" id="camperPercentText">50% كمبرة وتكتكة</span>
                            </div>
                        </div>

                        <!-- Tactical Advice -->
                        <div class="intel-card">
                            <div class="intel-card-header">
                                <div class="intel-card-title">
                                    <span>⚔️</span>
                                    <span>نصيحة الاشتباك التكتيكي</span>
                                </div>
                            </div>
                            <div class="stat-subtext" id="mbtiAdvice" style="margin-top: 10px; font-size: 13px; line-height: 1.7; color: #cbd5e1;">
                                جاري تحليل نقاط القوة والضعف للمهارات المجهزة...
                            </div>
                        </div>
                    </div>
                </div>

                <!-- Tab Panel 3: Full Combat Match Stats -->
                <div class="intel-tab-panel" id="panel_combat">
                    <div id="combatStatsSection">
                        <!-- Stats Tabs -->
                        <div class="stats-tabs">
                            <button type="button" class="stats-tab-btn active" onclick="switchStatsTab('squad')">السكواد (Squad)</button>
                            <button type="button" class="stats-tab-btn" onclick="switchStatsTab('duo')">الديو (Duo)</button>
                            <button type="button" class="stats-tab-btn" onclick="switchStatsTab('solo')">السولو (Solo)</button>
                            <button type="button" class="stats-tab-btn" onclick="switchStatsTab('cs')">كلاش سكواد (CS)</button>
                        </div>

                        <!-- Squad Panel -->
                        <div class="stats-content-panel active" id="panelSquad">
                            <div class="combat-stats-grid" id="squadStatsGrid"></div>
                        </div>

                        <!-- Duo Panel -->
                        <div class="stats-content-panel" id="panelDuo">
                            <div class="combat-stats-grid" id="duoStatsGrid"></div>
                        </div>

                        <!-- Solo Panel -->
                        <div class="stats-content-panel" id="panelSolo">
                            <div class="combat-stats-grid" id="soloStatsGrid"></div>
                        </div>

                        <!-- CS Panel -->
                        <div class="stats-content-panel" id="panelCs">
                            <div class="combat-stats-grid" id="csStatsGrid"></div>
                        </div>
                    </div>
                </div>

                <!-- Tab Panel 4: Seasons, Passes & Wishlist -->
                <div class="intel-tab-panel" id="panel_seasons">
                    <!-- Passes & Badges Section -->
                    <div id="passesSection">
                        <div class="passes-header">
                            <div class="passes-title">
                                <svg viewBox="0 0 24 24" width="20" height="20" fill="currentColor" color="#ffd700">
                                    <polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2" />
                                </svg>
                                <span>سجل الفايرباس وبطاقات النخبة (Passes History)</span>
                            </div>
                        </div>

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

                    <!-- Wishlist Section -->
                    <div id="wishlistSection" style="margin-top: 24px;">
                        <div class="wardrobe-header">
                            <div class="wardrobe-title">
                                <svg viewBox="0 0 24 24" width="18" height="18" fill="currentColor" color="#ec4899">
                                    <path d="M12 21.35l-1.45-1.32C5.4 15.36 2 12.28 2 8.5 2 5.42 4.42 3 7.5 3c1.74 0 3.41.81 4.5 2.09C13.09 3.81 14.76 3 16.5 3 19.58 3 22 5.42 22 8.5c0 3.78-3.4 6.86-8.55 11.54L12 21.35z" />
                                </svg>
                                <span>قائمة أمنيات اللاعب (Wishlist Items)</span>
                            </div>
                            <span class="badge-count" id="wishlistCount">0 عناصر</span>
                        </div>
                        <div class="wishlist-grid" id="wishlistGrid"></div>
                    </div>
                </div>

                <!-- Tab Panel 5: Guild & Pet & Bio -->
                <div class="intel-tab-panel" id="panel_guild">
                    <div class="two-cols-grid">
                        <!-- Guild -->
                        <div class="info-panel">
                            <div class="info-panel-title">
                                <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" color="#34d399">
                                    <path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z" />
                                </svg>
                                <span>بيانات النقابة (Guild / Clan)</span>
                            </div>
                            <div class="info-panel-row"><span>اسم النقابة:</span><span id="resGuildName">بدون كلان</span></div>
                            <div class="info-panel-row"><span>معرّف النقابة (ID):</span><span id="resGuildId">-</span></div>
                            <div class="info-panel-row"><span>مستوى النقابة:</span><span id="resGuildLevel">-</span></div>
                            <div class="info-panel-row"><span>سعة الأعضاء:</span><span id="resGuildMembers">-</span></div>
                            <div class="info-panel-row" id="resGuildCaptainRow" style="display: none;"><span>قائد النقابة:</span><span id="resGuildCaptain">-</span></div>
                        </div>

                        <!-- Pet -->
                        <div class="info-panel">
                            <div class="info-panel-title">
                                <svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" color="#fbbf24">
                                    <circle cx="12" cy="12" r="10" />
                                    <path d="M8 14s1.5 2 4 2 4-2 4-2" />
                                </svg>
                                <span>الحيوان الأليف (Pet Companion)</span>
                            </div>
                            <div class="pet-panel-inner">
                                <div class="pet-img-wrap" id="petImgWrap">
                                    <img id="resPetImg" src="" alt="Pet" onerror="this.parentElement.style.display='none';">
                                </div>
                                <div style="flex: 1;">
                                    <div class="info-panel-row"><span>الاسم:</span><span id="resPetName">لا يوجد</span></div>
                                    <div class="info-panel-row"><span>المستوى:</span><span id="resPetLevel">-</span></div>
                                    <div class="info-panel-row"><span>نقاط الخبرة:</span><span id="resPetExp">-</span></div>
                                </div>
                            </div>
                        </div>
                    </div>

                    <!-- Bio / Signature -->
                    <div class="bio-box" id="bioContainer" style="margin-top: 16px;">
                        <div class="bio-box-title">السيرة الذاتية والتوقيع (Bio / Signature):</div>
                        <div class="bio-text" id="resBio">-</div>
                    </div>
                </div>

                <!-- Community Legal Disclaimer Card -->
                <div class="legal-disclaimer-box">
                    <span>🛡️ <strong>إخلاء مسؤولية قانوني:</strong> أداة «نيشان — محلل حسابات Free Fire» هي أداة مجتمعية مستقلة وغير تابعة أو معتمدة رسمياً من شركة Garena. جميع حقوق اللعبة، الشعارات، والشخصيات هي ملك حصري لشركة Garena.</span>
                </div>
'''

content = content[:idx_start] + three_layer_html + content[idx_end:]

# 7. Update Footer Disclaimer
old_footer = '''            جميع الحقوق محفوظة © 2026 تطبيق نيشان (Nishan App) | خدمة فحص حسابات فري فاير الرسمية'''
new_footer = '''            جميع الحقوق محفوظة © 2026 منصة نيشان (Nishan App) | أداة مجتمعية مستقلة لتحليل حسابات Free Fire (غير تابعة لـ Garena)'''
assert old_footer in content, "old_footer not found"
content = content.replace(old_footer, new_footer, 1)

# 8. Update bragText in JS
old_brag = '''const bragText = `🏆 بطاقة مقاتل Free Fire الرسمية | تطبيق نيشان 🏆\\n` +'''
new_brag = '''const bragText = `🏆 تقرير مقاتل Free Fire | منصة نيشان 🏆\\n` +'''
assert old_brag in content, "old_brag not found"
content = content.replace(old_brag, new_brag, 1)

# 9. Add switchIntelTab function in JS
js_marker = '''        function switchStatsTab(mode) {'''
new_js_fn = '''        function switchIntelTab(tabKey) {
            document.querySelectorAll('.intel-tab-btn').forEach(btn => btn.classList.remove('active'));
            document.querySelectorAll('.intel-tab-panel').forEach(panel => panel.classList.remove('active'));

            const btn = document.getElementById('tabBtn_' + tabKey);
            const panel = document.getElementById('panel_' + tabKey);
            if (btn) btn.classList.add('active');
            if (panel) panel.classList.add('active');
        }

        function switchStatsTab(mode) {'''
assert js_marker in content, "js_marker not found"
content = content.replace(js_marker, new_js_fn, 1)

# 10. Call switchIntelTab('wardrobe') on new profile render
render_marker = '''        function renderPlayerProfile(data, cleanId) {'''
render_reset = '''        function renderPlayerProfile(data, cleanId) {
            switchIntelTab('wardrobe');'''
assert render_marker in content, "render_marker not found"
content = content.replace(render_marker, render_reset, 1)

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)

print("SUCCESS: 3-Layer Architecture, Community Disclaimer, and Official Removal Applied!")
