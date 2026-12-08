Created At: 2026-10-10T12:49:35+03:00
Completed At: 2026-10-10T12:49:35+03:00
File Path: `file:///c:/Users/user/Desktop/aps/nishan_app_new/backend/dashboard/templates/dashboard/free_fire_check.html`
Total Lines: 4570
Total Bytes: 242789
Showing lines 3800 to 4570
Content truncated: showing bytes 0-46080 of 48205. To see more, call this tool again with the same line range and ContentOffset=46080.
The following code has been modified to include a line number before every line, in the format: <line_number>: <original_line>. Please note that any changes targeting the original code should remove the line number, colon, and leading space.


            // Round 4: Likes & Popularity

            const likes1 = parseInt(p1.likes) || 0;

            const likes2 = parseInt(p2.likes) || 0;

            const r4Win = likes1 > likes2 ? 1 : (likes2 > likes1 ? 2 : 0);

            if (r4Win === 1) p1Score++; else if (r4Win === 2) p2Score++;



            // Round 5: Aura Score

            const aura1 = FFIntelligenceEngine.calcAuraScore(p1).aura;

            const aura2 = FFIntelligenceEngine.calcAuraScore(p2).aura;

            const r5Win = aura1 > aura2 ? 1 : (aura2 > aura1 ? 2 : 0);

            if (r5Win === 1) p1Score++; else if (r5Win === 2) p2Score++;



            const overallWinner = p1Score > p2Score ? 1 : (p2Score > p1Score ? 2 : 0);

            const winner = overallWinner === 1 ? p1 : (overallWinner === 2 ? p2 : null);

            const loser = overallWinner === 1 ? p2 : (overallWinner === 2 ? p1 : null);



            // Brutal Verdict Text (Real AI Verdict if present)

            let verdictRoast = "";

            if (aiVerdict && aiVerdict.verdict_roast) {

                verdictRoast = `🤖 <strong>حكم الذكاء الاصطناعي القاسي:</strong> ` + aiVerdict.verdict_roast;

            } else if (overallWinner !== 0) {

                verdictRoast = `سحق تاريخي بدون رحمة! <strong>${winner.nickname}</strong> اكتسح المواجهة بنتيجة <strong>(${Math.max(p1Score, p2Score)} - ${Math.min(p1Score, p2Score)})</strong>. أما <strong>${loser.nickname}</strong> فعليه العودة للتدريب في اللوبي فوراً وطلب النصيحة قبل دخول أي روم! 🤡💨`;

            } else {

                verdictRoast = `تعادل تاريخي نادر بين عملاقين! كلا اللاعبين يمتلكان أرقاماً متقاربة جداً وهيبة تجعل المواجهة بينهما ملحمة لا تنتهي إلا برصاصة زون أخيرة! ⚔️🔥`;

            }



            // Duo Chemistry Calculation (Real AI Synergy note if present)

            const active1 = ((p1.skills || []).find(s => s.is_active) || {}).id;

            const active2 = ((p2.skills || []).find(s => s.is_active) || {}).id;

            let duoChem = 75;

            let duoNote = "";



            if (aiVerdict && aiVerdict.duo_synergy_note) {

                duoNote = aiVerdict.duo_synergy_note;

                duoChem = 88;

            } else if ((active1 === '4801' && active2 === '3701') || (active1 === '3701' && active2 === '4801')) {

                duoChem = 98;

                duoNote = "ثنائي خارق للعادة! (تاتسويا راشر سريع + ديميتري إنعاش مستمر) = سكواد لا يُقهر بالرانك! 🔥👑";

            } else if (active1 === active2) {

                duoChem = 52;

                duoNote = "كلاكما يستخدم نفس المهارة النشطة بالضبط! الأفضل لأحدكما التبديل إلى مهارة داعمة لتفادي تكرار الأدوار.";

            } else {

                duoChem = 86;

                duoNote = "توافق قتالي ممتاز.. توزيع المهام بين الاقتحام والتغطية يعطيكما أفضلية فوز بنسبة عالية في أي روم ديو!";

            }



            // Build HTML

            container.innerHTML = `

                <div class="vs-arena-card">

                    <div class="vs-header-banner">

                        <h2>🥊 حلبة المواجهة والحكم القاسي (1v1 Brutal Arena)</h2>

                        <div style="font-size: 13px; color: #94a3b8; margin-top: 4px;">مقارنة شاملة وجهاً لوجه مع التحكيم بالذكاء الاصطناعي</div>

                    </div>



                    <!-- Fighters Row -->

                    <div class="vs-fighters-row">

                        <!-- Fighter 1 -->

                        <div class="fighter-col ${overallWinner === 1 ? 'winner-glow' : (overallWinner === 2 ? 'loser-glow' : '')}">

                            ${overallWinner === 1 ? '<span class="fighter-crow-badge">👑 الفائز الساحق</span>' : (overallWinner === 2 ? '<span class="fighter-loser-badge">🤡 ضحية اللوبي</span>' : '')}

                            <img src="${p1.head_pic_url || '/static/dashboard/img/v_badge_official.png'}" class="fighter-avatar" alt="${p1.nickname}" onerror="this.src='/static/dashboard/img/v_badge_official.png';">

                            <div class="fighter-name">${p1.nickname}</div>

                            <div class="fighter-uid">#${p1.uid} | لفل ${p1.level}</div>

                            <div class="badge-era" style="font-size: 11px;">${p1.account_era || 'لاعب نشط'}</div>

                        </div>



                        <!-- VS Center Badge -->

                        <div style="display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px;">

                            <div class="vs-divider-icon" style="width: 58px; height: 58px; font-size: 26px;">VS</div>

                            <div style="font-size: 18px; font-weight: 900; color: #ffd700;">${p1Score} - ${p2Score}</div>

                        </div>



                        <!-- Fighter 2 -->

                        <div class="fighter-col ${overallWinner === 2 ? 'winner-glow' : (overallWinner === 1 ? 'loser-glow' : '')}">

                            ${overallWinner === 2 ? '<span class="fighter-crow-badge">👑 الفائز الساحق</span>' : (overallWinner === 1 ? '<span class="fighter-loser-badge">🤡 ضحية اللوبي</span>' : '')}

                            <img src="${p2.head_pic_url || '/static/dashboard/img/v_badge_official.png'}" class="fighter-avatar" alt="${p2.nickname}" onerror="this.src='/static/dashboard/img/v_badge_official.png';">

                            <div class="fighter-name">${p2.nickname}</div>

                            <div class="fighter-uid">#${p2.uid} | لفل ${p2.level}</div>

                            <div class="badge-era" style="font-size: 11px;">${p2.account_era || 'لاعب نشط'}</div>

                        </div>

                    </div>



                    <!-- Round by Round Comparison -->

                    <div class="round-battles-grid">

                        <div class="round-card">

                            <div class="round-val ${r1Win === 1 ? 'won' : ''}">${p1.account_age || (days1 + ' يوم')} ${r1Win === 1 ? '👑' : ''}</div>

                            <div class="round-center-label">الجولة 1: عراقة الحساب والأقدمية</div>

                            <div class="round-val ${r1Win === 2 ? 'won' : ''}">${r1Win === 2 ? '👑 ' : ''}${p2.account_age || (days2 + ' يوم')}</div>

                        </div>



                        <div class="round-card">

                            <div class="round-val ${r2Win === 1 ? 'won' : ''}">المستوى ${lvl1} ${r2Win === 1 ? '👑' : ''}</div>

                            <div class="round-center-label">الجولة 2: صراع المستوى والخبرة</div>

                            <div class="round-val ${r2Win === 2 ? 'won' : ''}">${r2Win === 2 ? '👑 ' : ''}المستوى ${lvl2}</div>

                        </div>



                        <div class="round-card">

                            <div class="round-val ${r3Win === 1 ? 'won' : ''}">${p1.br_rank_title || '-'} (${p1.br_points || 0} ن) ${r3Win === 1 ? '👑' : ''}</div>

                            <div class="round-center-label">الجولة 3: عرش الرتب التنافسية</div>

                            <div class="round-val ${r3Win === 2 ? 'won' : ''}">${r3Win === 2 ? '👑 ' : ''}${p2.br_rank_title || '-'} (${p2.br_points || 0} ن)</div>

                        </div>



                        <div class="round-card">

                            <div class="round-val ${r4Win === 1 ? 'won' : ''}">${likes1.toLocaleString()} إعجاب ${r4Win === 1 ? '👑' : ''}</div>

                            <div class="round-center-label">الجولة 4: الشعبية واللايكات</div>

                            <div class="round-val ${r4Win === 2 ? 'won' : ''}">${r4Win === 2 ? '👑 ' : ''}${likes2.toLocaleString()} إعجاب</div>

                        </div>



                        <div class="round-card">

                            <div class="round-val ${r5Win === 1 ? 'won' : ''}">+${aura1.toLocaleString()} Aura ${r5Win === 1 ? '👑' : ''}</div>

                            <div class="round-center-label">الجولة 5: مؤشر الأورا والهيبة</div>

                            <div class="round-val ${r5Win === 2 ? 'won' : ''}">${r5Win === 2 ? '👑 ' : ''}+${aura2.toLocaleString()} Aura</div>

                        </div>

                    </div>



                    <!-- The Brutal Verdict Box -->

                    <div class="verdict-box">

                        <div class="verdict-title">

                            <span>⚖️</span>

                            <span>الحكم القاسي للمواجهة: ${overallWinner === 1 ? p1.nickname + ' هو الحاكم المطلق 👑' : (overallWinner === 2 ? p2.nickname + ' هو الحاكم المطلق 👑' : 'تعادل الأساطير ⚔️')}</span>

                        </div>

                        <div class="verdict-roast">${verdictRoast}</div>

                    </div>



                    <!-- Duo Chemistry Card -->

                    <div class="duo-chemistry-card">

                        <div style="font-size: 15px; font-weight: 800; color: #c084fc;">🤝 فاحص التوافق الكيميائي للثنائي (Duo Chemistry Matcher)</div>

                        <div class="duo-chem-score">${duoChem}%</div>

                        <div style="font-size: 13px; color: #e2e8f0; font-weight: 700; max-width: 650px; margin: 0 auto;">${duoNote}</div>

                    </div>

                </div>

            `;



            container.style.display = 'block';

            container.scrollIntoView({ behavior: 'smooth', block: 'start' });

        }



        function checkPlayerId() {

            const rawId = input.value.trim();

            const cleanId = rawId.replace(/[^0-9]/g, '');



            if (!cleanId || cleanId.length < 5) {

                errorAlert.innerText = 'يرجى إدخال معرّف لاعب صحيح يتكون من 5 أرقام على الأقل.';

                errorAlert.style.display = 'block';

                resultContainer.style.display = 'none';

                input.focus();

                return;

            }



            errorAlert.style.display = 'none';

            resultContainer.style.display = 'none';



            lookupBtn.disabled = true;

            lookupBtn.innerHTML = '<span>جاري فحص الحساب...</span>';

            progressBox.style.display = 'block';



            const s1 = document.getElementById('step1');

            const s2 = document.getElementById('step2');

            const s3 = document.getElementById('step3');



            s1.className = 'progress-step active';

            s2.className = 'progress-step';

            s3.className = 'progress-step';



            setTimeout(() => { s1.className = 'progress-step done'; s2.className = 'progress-step active'; }, 500);

            setTimeout(() => { s2.className = 'progress-step done'; s3.className = 'progress-step active'; }, 1000);



            const selectedRegion = regionSelect.value;

            const apiUrl = `/api/free-fire-lookup/?id=${encodeURIComponent(cleanId)}&region=${encodeURIComponent(selectedRegion)}`;



            fetch(apiUrl)

                .then(res => {

                    if (!res.ok) {

                        throw new Error(`HTTP_${res.status}`);

                    }

                    return res.json();

                })

                .then(data => {

                    progressBox.style.display = 'none';

                    lookupBtn.disabled = false;

                    lookupBtn.innerHTML = `

                        <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.5"><circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/></svg>

                        <span>فحص الحساب واستخراج كافة التفاصيل</span>

                    `;



                    if (data && data.status === 'success') {

                        try {

                            renderPlayerProfile(data, cleanId);

                        } catch (renderErr) {

                            console.error('Profile render exception:', renderErr);

                        }

                    } else {

                        errorAlert.innerText = (data && data.message) ? data.message : 'لم يتم العثور على هذا الحساب، يرجى التأكد من كتابة الآيدي بشكل صحيح.';

                        errorAlert.style.display = 'block';

                    }

                })

                .catch(err => {

                    progressBox.style.display = 'none';

                    lookupBtn.disabled = false;

                    lookupBtn.innerHTML = `

                        <svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2.5"><circle cx="11" cy="11" r="8"/><line x1="21" y1="21" x2="16.65" y2="16.65"/></svg>

                        <span>فحص الحساب واستخراج كافة التفاصيل</span>

                    `;

                    console.error('Fetch error:', err);

                    if (err && err.message && (err.message.includes('504') || err.message.includes('502'))) {

                        errorAlert.innerText = 'استغرقت الاستجابة من سيرفرات اللعبة وقتاً أطول من المعتاد، يرجى إعادة المحاولة.';

                    } else {

                        errorAlert.innerText = 'حدث خطأ أثناء الاتصال بالخادم، يرجى المحاولة مرة أخرى.';

                    }

                    errorAlert.style.display = 'block';

                });

        }



        function renderPlayerProfile(data, cleanId) {

            switchIntelTab('wardrobe');

            // 1. Basic & Header

            

            // AI Intelligence & Roast Execution

            currentLoadedPlayerData = data;

            const btnUseCurrent = document.getElementById('btnUseCurrentAsP1');

            if (btnUseCurrent) btnUseCurrent.style.display = 'inline-block';



            // Spy radar

            handleSpyRadarCheck(data);



            // Dynamic AI Title

            const intel = data.ai_intel;

            const dynamicTitle = (intel && intel.dynamic_title) ? intel.dynamic_title : FFIntelligenceEngine.generateAITitle(data);

            const titleElem = document.getElementById('aiDynamicTitleText');

            if (titleElem) titleElem.innerText = dynamicTitle;



            // AI Evaluation / Roast

            const roastElem = document.getElementById('aiRoastText');

            if (roastElem) {

                if (intel && intel.overall_evaluation) {

                    roastElem.innerHTML = currentRoastTone === 'overall' ? intel.overall_evaluation : (intel.tactical_analysis || intel.overall_evaluation);

                } else if (intel && intel.roast_savage) {

                    roastElem.innerHTML = currentRoastTone === 'overall' ? (intel.roast_royal || intel.roast_savage) : intel.roast_savage;

                } else {

                    roastElem.innerHTML = FFIntelligenceEngine.generateRoast(data, 'overall');

                }

            }



            // Account Status Note

            const statusNoteWrap = document.getElementById('aiStatusNoteWrap');

            const statusNoteText = document.getElementById('aiStatusNoteText');

            if (statusNoteWrap && statusNoteText) {

                if (intel && intel.account_status_note) {

                    statusNoteText.innerText = intel.account_status_note;

                    statusNoteWrap.style.display = 'block';

                } else {

                    statusNoteWrap.style.display = 'none';

                }

            }



            // Drip Check (Dynamic Score and piece-by-piece analysis)

            const drip = FFIntelligenceEngine.evaluateDrip(data);

            const dripScoreVal = document.getElementById('dripScoreVal');

            if (dripScoreVal) {

                dripScoreVal.innerText = (intel && intel.drip_score) ? (intel.drip_score + '%') : (drip.score + '%');

            }

            const dripRankTitle = document.getElementById('dripRankTitle');

            if (dripRankTitle) {

                dripRankTitle.innerText = (intel && intel.drip_title) ? intel.drip_title : drip.rank;

            }

            const dripQuoteText = document.getElementById('dripQuoteText');

            if (dripQuoteText) {

                dripQuoteText.innerText = (intel && intel.drip_verdict) ? intel.drip_verdict : ((intel && intel.drip_review) ? intel.drip_review : drip.comment);

            }



            // Tryhard vs Camper

            const tc = FFIntelligenceEngine.calcTryhardCamper(data);

            const barTryhard = document.getElementById('barTryhardPart');

            if (barTryhard) barTryhard.style.width = tc.tryhard + '%';

            const barCamper = document.getElementById('barCamperPart');

            if (barCamper) barCamper.style.width = tc.camper + '%';

            const tryhardText = document.getElementById('tryhardPercentText');

            if (tryhardText) tryhardText.innerText = tc.tryhard + '% حرق ورش';

            const camperText = document.getElementById('camperPercentText');

            if (camperText) camperText.innerText = tc.camper + '% كمبرة وتكتيك';

            const tryhardDominance = document.getElementById('tryhardDominance');

            if (tryhardDominance) tryhardDominance.innerText = tc.title;



            // Aura & Flex

            const aura = FFIntelligenceEngine.calcAuraScore(data);

            const auraScoreVal = document.getElementById('auraScoreVal');

            if (auraScoreVal) auraScoreVal.innerText = '+' + aura.aura.toLocaleString();

            const auraRankTitle = document.getElementById('auraRankTitle');

            if (auraRankTitle) auraRankTitle.innerText = aura.rank;

            const auraChipsWrap = document.getElementById('auraChipsWrap');

            if (auraChipsWrap) {

                auraChipsWrap.innerHTML = aura.chips.map(c => `<span class="aura-chip">${c}</span>`).join('');

            }



            // Gamer MBTI

            const mbti = FFIntelligenceEngine.calcGamerArchetype(data);

            const mbtiCode = document.getElementById('mbtiCode');

            if (mbtiCode) mbtiCode.innerText = mbti.code;

            const mbtiTitle = document.getElementById('mbtiTitle');

            if (mbtiTitle) mbtiTitle.innerText = mbti.title;

            const mbtiWeapon = document.getElementById('mbtiWeapon');

            if (mbtiWeapon) mbtiWeapon.innerText = mbti.weapon;

            const mbtiAdvice = document.getElementById('mbtiAdvice');

            if (mbtiAdvice) {

                mbtiAdvice.innerText = (intel && intel.tactical_analysis) ? intel.tactical_analysis : ((intel && intel.tactical_advice) ? intel.tactical_advice : mbti.advice);

            }



            // Daily Zodiac

            const zodiac = FFIntelligenceEngine.calcDailyZodiac(cleanId);

            const dailyLuckyWeapon = document.getElementById('dailyLuckyWeapon');

            if (dailyLuckyWeapon) dailyLuckyWeapon.innerText = zodiac.weapon;

            const dailyDropZone = document.getElementById('dailyDropZone');

            if (dailyDropZone) dailyDropZone.innerText = zodiac.spot;

            const dailyTipText = document.getElementById('dailyTipText');

            if (dailyTipText) dailyTipText.innerText = zodiac.tip;



            document.getElementById('resNickname').innerText = data.nickname || 'لاعب فري فاير';

            document.getElementById('resUid').innerText = data.uid || cleanId;

            document.getElementById('resLevel').innerText = data.level || '-';

            document.getElementById('resAccountEra').innerText = data.account_era || 'لاعب نشط';



            // V-Badge Partner Status

            const vBadgeElem = document.getElementById('resVBadge');

            if (data.has_v_badge) {

                vBadgeElem.style.display = 'inline-flex';

            } else {

                vBadgeElem.style.display = 'none';

            }



            // Guest Account Tag (only show if guest, hide if linked)

            const guestBadgeElem = document.getElementById('resGuestBadge');

            if (data.is_guest) {

                guestBadgeElem.style.display = 'inline-flex';

            } else {

                guestBadgeElem.style.display = 'none';

            }



            if (data.exp && data.exp !== '-' && data.exp !== '0') {

                const expNum = Number(data.exp);

                document.getElementById('resExpText').innerText = 'خبرة: ' + (isNaN(expNum) ? data.exp : expNum.toLocaleString());

            }



            const likesNum = Number(data.likes || 0);

            document.getElementById('resLikes').innerText = isNaN(likesNum) ? (data.likes || '0') : likesNum.toLocaleString();

            document.getElementById('resRegion').innerText = data.region || 'Global';

            document.getElementById('resRegionCode').innerText = 'Region: ' + (data.region_code || '-');

            document.getElementById('resAccountAge').innerText = data.account_age || '-';

            document.getElementById('resCreatedDate').innerText = 'أنشئ في: ' + (data.created_at || '-');

            const csVal = String(data.credit_score || '100');

            document.getElementById('resCreditScore').innerText = csVal.includes('/') ? csVal : (csVal + ' / 100');



            // Banner

            const bannerBox = document.getElementById('profileHeaderBanner');

            if (data.banner_url) bannerBox.style.backgroundImage = `url('${data.banner_url}')`;

            else bannerBox.style.backgroundImage = 'none';



            // Avatar & Pin

            const avatarImg = document.getElementById('playerAvatarImg');

            avatarImg.src = data.head_pic_url || (data.avatar_id ? `https://ff-itmes-api.vercel.app/?item_id=${data.avatar_id}` : '');



            const pinImg = document.getElementById('pinBadgeImg');

            if (data.pin_url) {

                pinImg.src = data.pin_url;

                pinImg.style.display = 'block';

            } else {

                pinImg.style.display = 'none';

            }



            // Weapon Preview

            const wb = document.getElementById('weaponBadge');

            const wImg = document.getElementById('weaponImg');

            if (data.weapon_img) {

                wImg.src = data.weapon_img;

                wb.style.display = 'flex';

            } else {

                wb.style.display = 'none';

            }



            // 2. Official Competitive Ranks (Authentic Free Fire PNG Emblems)

            const br = data.br_rank || {};

            const cs = data.cs_rank || {};

            document.getElementById('resBrRankTitle').innerText = data.br_rank_title || br.title || 'برونزي (Bronze)';

            const brPts = Number(data.br_points || 0);

            document.getElementById('resBrPoints').innerText = isNaN(brPts) ? (data.br_points || '0') : brPts.toLocaleString();

            document.getElementById('resBrMaxRank').innerText = data.br_max_rank || '-';

            const brImgEl = document.getElementById('resBrRankImg');

            if (br.badge_img) {

                brImgEl.src = br.badge_img;

            }



            document.getElementById('resCsRankTitle').innerText = data.cs_rank_title || cs.title || 'برونزي (Bronze)';

            const csPts = Number(data.cs_points || 0);

            document.getElementById('resCsPoints').innerText = isNaN(csPts) ? (data.cs_points || '0') : csPts.toLocaleString();

            document.getElementById('resCsMaxRank').innerText = data.cs_max_rank || '-';

            const csImgEl = document.getElementById('resCsRankImg');

            if (cs.badge_img) {

                csImgEl.src = cs.badge_img;

            }

            csImgEl.onerror = function () {

                this.onerror = null;

                const tier = cs.tier_code || 'B1';

                this.src = `https://www.freefiremania.com.br/images/patentes/br/${tier}-280x280.png`;

            };



            // 3. Main Hero Character (اكتفي بالشخصية الرئيسية فقط)

            const charHeroFull = (data.character && data.character.char_full_img) || data.char_full_img;

            const charImg = charHeroFull || (data.character && data.character.char_img) || (data.avatar_id ? `https://ff-itmes-api.vercel.app/?item_id=${data.avatar_id}` : '') || 'https://www.freefiremania.com.br/images/personagem/alok-pequena.png';

            const charHeroImg = document.getElementById('charHeroImg');

            charHeroImg.src = charImg;

            charHeroImg.onerror = function () {

                this.onerror = null;

                this.src = 'https://www.freefiremania.com.br/images/personagem/alok-pequena.png';

            };

            document.getElementById('charHeroId').innerText = (data.avatar_id && data.avatar_id !== '0') ? `#${data.avatar_id}` : 'شخصية فري فاير';



            const skills = data.skills || [];

            const activeSkill = skills.find(s => s.is_active);

            if (activeSkill && activeSkill.character && activeSkill.character !== 'شخصية فري فاير') {

                document.getElementById('charHeroName').innerText = activeSkill.character;

            } else {

                document.getElementById('charHeroName').innerText = 'الشخصية المقاتلة';

            }



            // 4. Equipped Wardrobe (5 Standard Slots: Head, Mask, Top, Bottom, Shoes + Default Silhouettes)

            const clothes = data.clothes || [];

            const standardSlotKeys = ['head', 'mask', 'top', 'bottom', 'shoes'];



            let wardrobeHtml = '';

            let equippedCount = 0;

            standardSlotKeys.forEach(slotKey => {

                const slotDef = standardSlotsMap[slotKey];

                const foundItem = clothes.find(c => c.slot_key === slotKey);

                if (foundItem) {

                    equippedCount++;

                    wardrobeHtml += `

                        <div class="wardrobe-slot-card equipped-skin">

                            <div class="slot-badge-name">${slotDef.title}</div>

                            <div class="wardrobe-img-wrap">

                                <img src="${foundItem.image_url}" alt="${slotDef.title}" loading="lazy" onerror="handleWardrobeError(this, '${slotKey}')">

                            </div>

                            <div class="wardrobe-slot-desc" title="${slotDef.title}">مظهر مجهّز</div>

                            <span class="wardrobe-slot-tag tag-equipped">#${foundItem.item_id}</span>

                        </div>

                    `;

                } else {

                    wardrobeHtml += `

                        <div class="wardrobe-slot-card default-skin">

                            <div class="slot-badge-name">${slotDef.title}</div>

                            <div class="wardrobe-img-wrap">${slotDef.iconSvg}</div>

                            <div class="wardrobe-slot-desc">${slotDef.defaultLabel}</div>

                            <span class="wardrobe-slot-tag tag-default">افتراضي للشخصية</span>

                        </div>

                    `;

                }

            });



            // Extra clothes items (e.g. face paint, accessories)

            const extraClothes = clothes.filter(c => !standardSlotKeys.includes(c.slot_key));

            extraClothes.forEach(extra => {

                equippedCount++;

                wardrobeHtml += `

                    <div class="wardrobe-slot-card equipped-skin">

                        <div class="slot-badge-name">✨ ${extra.slot}</div>

                        <div class="wardrobe-img-wrap">

                            <img src="${extra.image_url}" alt="${extra.slot}" loading="lazy" onerror="this.onerror=null; this.parentElement.innerHTML='<span style=\\'font-size:32px;\\'>✨</span>';">

                        </div>

                        <div class="wardrobe-slot-desc">${extra.slot}</div>

                        <span class="wardrobe-slot-tag tag-equipped">#${extra.item_id}</span>

                    </div>

                `;

            });



            const wardrobeGrid = document.getElementById('wardrobeSlotsGrid');

            if (wardrobeGrid) wardrobeGrid.innerHTML = wardrobeHtml;

            const clothesCountElem = document.getElementById('clothesCount');

            if (clothesCountElem) clothesCountElem.innerText = `${equippedCount} مجهزة / 5 أساسية`;



            // Equipped Backpack & Weapons

            const loadoutGrid = document.getElementById('loadoutGrid');

            let loadoutHtml = '';

            if (data.backpack_img) {

                loadoutHtml += `

                    <div class="item-slot-card">

                        <div class="slot-title" style="color: #38bdf8;">حقيبة الظهر (Backpack)</div>

                        <div class="slot-img-wrap">

                            <img src="${data.backpack_img}" alt="Backpack" onerror="this.parentElement.parentElement.style.display='none';">

                        </div>

                        <div class="slot-desc">حقيبة مجهزة</div>

                        <span class="slot-sub">#${data.backpack_id}</span>

                    </div>

                `;

            }



            if (data.weapons && data.weapons.length > 0) {

                data.weapons.forEach((wp, idx) => {

                    loadoutHtml += `

                        <div class="item-slot-card">

                            <div class="slot-title" style="color: #f59e0b;">سلاح مجهز ${idx + 1}</div>

                            <div class="slot-img-wrap">

                                <img src="${wp.image_url}" alt="Weapon" onerror="this.parentElement.parentElement.style.display='none';">

                            </div>

                            <div class="slot-desc">مظهر السلاح</div>

                            <span class="slot-sub">#${wp.id}</span>

                        </div>

                    `;

                });

            }



            loadoutGrid.innerHTML = loadoutHtml;



            // 5. Full Combat Stats

            const stats = data.stats || {};

            function renderModeStats(containerId, m) {

                const el = document.getElementById(containerId);

                if (!m) {

                    el.innerHTML = '<div style="grid-column: 1/-1; text-align: center; color: #64748b; padding: 16px;">الإحصائيات غير متوفرة لهذا النمط حالياً</div>';

                    return;

                }

                el.innerHTML = `

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">معدل K/D</div>

                        <div class="combat-stat-value highlight">${m.kd || '0.0'}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">نسبة الفوز</div>

                        <div class="combat-stat-value highlight">${m.win_rate || '0'}%</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">نسبة الهيدشوت</div>

                        <div class="combat-stat-value red">${m.headshot_rate || '0'}%</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">المباريات</div>

                        <div class="combat-stat-value">${(m.games || 0).toLocaleString()}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">الانتصارات (Booyah)</div>

                        <div class="combat-stat-value">${(m.wins || 0).toLocaleString()}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">القتلات (Kills)</div>

                        <div class="combat-stat-value red">${(m.kills || 0).toLocaleString()}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">ضربات الرأس</div>

                        <div class="combat-stat-value">${(m.headshots || 0).toLocaleString()}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">أعلى قتلات في مباراة</div>

                        <div class="combat-stat-value highlight">${m.most_kills || 0}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">الضرر الإجمالي</div>

                        <div class="combat-stat-value cyan">${(m.damage || 0).toLocaleString()}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">المسافة المقطوعة</div>

                        <div class="combat-stat-value">${m.distance_km || 0} كم</div>

                    </div>

                `;

            }



            renderModeStats('squadStatsGrid', stats.squad);

            renderModeStats('duoStatsGrid', stats.duo);

            renderModeStats('soloStatsGrid', stats.solo);



            // Clash Squad (CS)

            const csStats = data.cs_stats || {};

            const csEl = document.getElementById('csStatsGrid');

            if (csStats.has_stats) {

                csEl.innerHTML = `

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">معدل K/D</div>

                        <div class="combat-stat-value highlight">${csStats.kd || '0.0'}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">نسبة الفوز</div>

                        <div class="combat-stat-value highlight">${csStats.win_rate || '0'}%</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">أفضل لاعب (MVP)</div>

                        <div class="combat-stat-value highlight">👑 ${csStats.mvp || 0}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">المباريات</div>

                        <div class="combat-stat-value">${(csStats.games || 0).toLocaleString()}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">الانتصارات</div>

                        <div class="combat-stat-value">${(csStats.wins || 0).toLocaleString()}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">القتلات</div>

                        <div class="combat-stat-value red">${(csStats.kills || 0).toLocaleString()}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">قتلات رباعية متتالية</div>

                        <div class="combat-stat-value highlight">🔥 ${csStats.quadra_kills || 0}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">قتلات ثلاثية متتالية</div>

                        <div class="combat-stat-value">${csStats.triple_kills || 0}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">إسقاط الأعداء (Knock)</div>

                        <div class="combat-stat-value">${(csStats.knock_downs || 0).toLocaleString()}</div>

                    </div>

                    <div class="combat-stat-box">

                        <div class="combat-stat-title">سلسلة الانتصارات</div>

                        <div class="combat-stat-value cyan">${csStats.streak || 0}</div>

                    </div>

                `;

            } else {

                csEl.innerHTML = '<div style="grid-column: 1/-1; text-align: center; color: #64748b; padding: 16px;">إحصائيات كلاش سكواد غير مسجلة لهذا اللاعب</div>';

            }



            // 6. Wishlist Items

            const wishlist = data.wishlist || [];

            const wishGrid = document.getElementById('wishlistGrid');

            const wishCount = document.getElementById('wishlistCount');

            if (wishlist.length > 0) {

                wishCount.innerText = wishlist.length + ' عناصر';

                wishGrid.innerHTML = wishlist.map(w => {

                    const releaseText = w.release_date || '-';

                    return `

                        <div class="wish-card">

                            <img src="${w.image_url}" alt="${w.category}" class="wish-img" loading="lazy" onerror="handleWishlistError(this, '${w.category}', '${releaseText}')">

                            <span class="wish-cat">${w.category}</span>

                            <span class="wish-date">${releaseText}</span>

                        </div>

                    `;

                }).join('');

                document.getElementById('wishlistSection').style.display = 'block';

            } else {

                document.getElementById('wishlistSection').style.display = 'none';

            }



            // 7. Passes & History (Booyah Pass & Elite Pass)

            const passes = data.passes || {};

            document.getElementById('currentPassBadges').innerHTML = `${passes.badge_cnt || 0} <span style="font-size: 13px; color: #e2e8f0; font-weight: 600;">شارة</span>`;

            const statusTag = document.getElementById('currentPassStatus');

            if (passes.has_elite_pass) {

                statusTag.innerText = 'فاير باس مفعل ✓';

                statusTag.className = 'pass-status-tag active';

            } else {

                statusTag.innerText = 'تصريح مجاني';

                statusTag.className = 'pass-status-tag free';

            }



            if (passes.current_badge_img) {

                document.getElementById('currentPassImg').src = passes.current_badge_img;

            }



            // Update Counts Strip

            const ownedCnt = passes.total_owned || 0;

            const unownedCnt = passes.total_unowned || 0;

            document.getElementById('passCountOwned').innerText = ownedCnt + ' مواسم';

            document.getElementById('passCountUnowned').innerText = unownedCnt + ' مواسم';

            document.getElementById('passActivationRate').innerText = (passes.activation_rate || 0) + '%';



            // Booyah Passes (Rendered with official BP vector emblem - 100% reliable, zero broken images)

            const booyahList = document.getElementById('booyahPassList');

            const booyahCounts = document.getElementById('booyahPassCounts');

            if (passes.booyah_passes && passes.booyah_passes.length > 0) {

                booyahCounts.innerText = `المفعلة: ${passes.booyah_owned || 0} | غير المفعلة: ${passes.booyah_unowned || 0}`;

                booyahList.innerHTML = passes.booyah_passes.map(p => {

                    const isOwned = p.owned;

                    return `

                        <div class="pass-item-card ${isOwned ? 'owned' : 'unowned'}">

                            <div class="pass-season-label" style="color: ${isOwned ? '#ff9800' : '#94a3b8'}; font-weight: 800;">BP S${p.season}</div>

                            <div class="bp-badge-icon">

                                <svg viewBox="0 0 100 100" class="bp-emblem-svg">

                                    <defs>

                                        <linearGradient id="bpGrad_${p.season}" x1="0%" y1="0%" x2="100%" y2="100%">

                                            <stop offset="0%" stop-color="${isOwned ? '#ffe066' : '#64748b'}"/>

                                            <stop offset="50%" stop-color="${isOwned ? '#ff5722' : '#334155'}"/>

                                            <stop offset="100%" stop-color="${isOwned ? '#d84315' : '#1e293b'}"/>

                                        </linearGradient>

                                    </defs>

                                    <polygon points="50,5 92,25 92,72 50,95 8,72 8,25" fill="url(#bpGrad_${p.season})" stroke="${isOwned ? '#ffd700' : 'rgba(255,255,255,0.12)'}" stroke-width="3"/>

                                    <polygon points="50,13 85,30 85,67 50,87 15,67 15,30" fill="#05132d"/>

                                    <text x="50" y="52" font-family="'Cairo', Arial, sans-serif" font-size="24" font-weight="900" fill="${isOwned ? '#ffd700' : '#94a3b8'}" text-anchor="middle">BP</text>

                                    <text x="50" y="73" font-family="'Cairo', monospace" font-size="16" font-weight="800" fill="${isOwned ? '#ffffff' : '#64748b'}" text-anchor="middle">S${p.season}</text>

                                </svg>

                            </div>

                            <div class="pass-badges-val" style="${isOwned ? 'color: #ffd700; font-weight: 800;' : 'color: #94a3b8;'}">

                                ${isOwned ? '<span>👑</span>' : '<span style="opacity: 0.5;">🔒</span>'}

                                <span>${p.badge_cnt}</span>

                            </div>

                        </div>

                    `;

                }).join('');

                document.getElementById('booyahPassesBlock').style.display = 'block';

            } else {

                document.getElementById('booyahPassesBlock').style.display = 'none';

            }



            // Elite Passes (EP S1 - S55)

            const eliteList = document.getElementById('elitePassList');

            const eliteCounts = document.getElementById('elitePassCounts');

            if (passes.elite_passes && passes.elite_passes.length > 0) {

                eliteCounts.innerText = `المفعلة: ${passes.elite_owned || 0} | غير المفعلة: ${passes.elite_unowned || 0}`;

                eliteList.innerHTML = passes.elite_passes.map(p => {

                    const badgeImgUrl = (p.badge_id && String(p.badge_id).length >= 6) ? `https://ff-itmes-api.vercel.app/?item_id=${p.badge_id}` : (p.season ? `https://ff-itmes-api.vercel.app/?item_id=100100${String(p.season).padStart(4, '0')}` : '');

                    const isOwned = p.owned;

                    const fallbackSvg = `data:image/svg+xml;utf8,<svg xmlns=\\'http://www.w3.org/2000/svg\\' viewBox=\\'0 0 100 100\\'><polygon points=\\'50,5 92,25 92,72 50,95 8,72 8,25\\'
<truncated 1960 bytes>

NOTE: The output was truncated because it was too long. Use a more targeted query or a smaller range to get the information you need.