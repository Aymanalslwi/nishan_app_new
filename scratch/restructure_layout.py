import re

path = r'c:\Users\user\Desktop\aps\nishan_app_new\backend\dashboard\templates\dashboard\free_fire_check.html'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Extract passesSection from wherever it currently is in the file
passes_match = re.search(r'(<!-- Passes & Badges Section -->[\s\S]*?</div>\s*</div>\s*</div>\s*</div>)', content)
if not passes_match:
    # Try searching for passesSection div
    passes_match = re.search(r'(<div id="passesSection">[\s\S]*?<!-- Elite Passes History -->[\s\S]*?</div>\s*</div>\s*</div>)', content)

# Or we can just get the complete clean passesSection HTML:
clean_passes_html = """                <!-- =======================================================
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
                </div>"""

clean_wishlist_html = """                <!-- =======================================================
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
                </div>"""

# Remove panel_seasons completely from inside the dossier
panel_seasons_regex = re.compile(r'<!-- Tab Panel 4: Seasons, Passes & Wishlist -->[\s\S]*?id="panel_seasons"[\s\S]*?</div>\s*</div>\s*(?=<!-- Tab Panel 5)', re.DOTALL)
if panel_seasons_regex.search(content):
    content = panel_seasons_regex.sub('', content)
    print("Removed old panel_seasons from inside dossier tabs!")
else:
    # Try more direct search
    idx_ps = content.find('id="panel_seasons"')
    if idx_ps != -1:
        idx_pg = content.find('<!-- Tab Panel 5: Guild & Pet & Bio -->')
        if idx_pg == -1:
            idx_pg = content.find('id="panel_guild"')
        # find the start before id="panel_seasons"
        start_del = content.rfind('<div class="intel-tab-panel"', 0, idx_ps)
        content = content[:start_del] + content[idx_pg:]
        print("Removed panel_seasons via direct substring!")

# Remove any trailing junk after </html> or after </script>
idx_script_end = content.find('</script>')
if idx_script_end != -1:
    idx_body_end = content.find('</body>', idx_script_end)
    if idx_body_end != -1:
        content = content[:idx_body_end] + "</body>\n\n</html>"
        print("Cleaned all trailing junk after </body>!")

# Now insert clean_passes_html and clean_wishlist_html right after the main Dossier card closes
# The Dossier card has id="panel_guild" at the end
idx_guild_panel = content.find('id="panel_guild"')
if idx_guild_panel != -1:
    # Find the closing </div> of panel_guild, and the closing </div> of profile-card (Layer 3)
    # Right before <!-- Promo Banner: Recharge with Nishan -->
    promo_start = content.find('<!-- Promo Banner: Recharge with Nishan -->')
    if promo_start != -1:
        content = content[:promo_start] + clean_passes_html + "\n\n" + clean_wishlist_html + "\n\n                " + content[promo_start:]
        print("Successfully inserted Passes and Wishlist as clean standalone sections inside resultContainer!")
    else:
        print("Warning: promo_start not found!")

with open(path, 'w', encoding='utf-8') as out:
    out.write(content)
print("File updated with clean unified layout.")
