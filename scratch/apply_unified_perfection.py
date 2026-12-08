# -*- coding: utf-8 -*-
import re

file_path = 'backend/dashboard/templates/dashboard/free_fire_check.html'
with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# 1. Close the profile-card after the legal disclaimer box
disclaimer_marker = """                <!-- Community Legal Disclaimer Card -->
                <div class="legal-disclaimer-box">
                    <span>🛡️ <strong>إخلاء مسؤولية قانوني:</strong> أداة «نيشان — محلل حسابات Free Fire» هي أداة مجتمعية مستقلة وغير تابعة أو معتمدة رسمياً من شركة Garena. جميع حقوق اللعبة، الشعارات، والشخصيات هي ملك حصري لشركة Garena.</span>
                </div>"""

closed_disclaimer_marker = """                <!-- Community Legal Disclaimer Card -->
                <div class="legal-disclaimer-box">
                    <span>🛡️ <strong>إخلاء مسؤولية قانوني:</strong> أداة «نيشان — محلل حسابات Free Fire» هي أداة مجتمعية مستقلة وغير تابعة أو معتمدة رسمياً من شركة Garena. جميع حقوق اللعبة، الشعارات، والشخصيات هي ملك حصري لشركة Garena.</span>
                </div>
            </div> <!-- End of Player Dossier Profile Card -->"""

if disclaimer_marker in content:
    content = content.replace(disclaimer_marker, closed_disclaimer_marker, 1)
    print("1. Closed profile-card after disclaimer box!")
else:
    print("Warning: disclaimer_marker not found!")

# 2. Fix closing divs after CTA banner
cta_end_marker = """                        <span>شحن الجواهر عبر تطبيق نيشان</span>
                    </a>
                </div>
            </div>
        </div>
    </main>"""

clean_cta_end_marker = """                        <span>شحن الجواهر عبر تطبيق نيشان</span>
                    </a>
                </div> <!-- End of CTA Banner -->
        </div> <!-- End of resultContainer -->
    </main>"""

if cta_end_marker in content:
    content = content.replace(cta_end_marker, clean_cta_end_marker, 1)
    print("2. Fixed CTA end divs to match single container!")
else:
    print("Warning: cta_end_marker not found!")

# 3. Add Wishlist filter bar to standaloneWishlistCard
old_wishlist_card = """                <div class="profile-card" id="standaloneWishlistCard" style="margin-bottom: 24px; padding: 22px;">
                    <div id="wishlistSection">
                        <div class="wishlist-grid" id="wishlistGrid"></div>
                    </div>
                </div>"""

new_wishlist_card = """                <div class="profile-card" id="standaloneWishlistCard" style="margin-bottom: 24px; padding: 22px;">
                    <div id="wishlistSection">
                        <!-- Category Filter Pills -->
                        <div class="wish-filter-bar" id="wishFilterBar" style="display: flex; gap: 8px; flex-wrap: wrap; margin-bottom: 18px;">
                            <button type="button" class="wish-filter-pill active" data-filter="all" onclick="filterWishlist('all')">
                                <span>الكل</span>
                                <span class="filter-count" id="wishCountAll">0</span>
                            </button>
                            <button type="button" class="wish-filter-pill" data-filter="weapon" onclick="filterWishlist('weapon')">
                                <span>مظاهر الأسلحة</span>
                                <span class="filter-count" id="wishCountWeapon">0</span>
                            </button>
                            <button type="button" class="wish-filter-pill" data-filter="clothing" onclick="filterWishlist('clothing')">
                                <span>أزياء وملابس</span>
                                <span class="filter-count" id="wishCountClothing">0</span>
                            </button>
                            <button type="button" class="wish-filter-pill" data-filter="emote" onclick="filterWishlist('emote')">
                                <span>رقصات وحركات</span>
                                <span class="filter-count" id="wishCountEmote">0</span>
                            </button>
                            <button type="button" class="wish-filter-pill" data-filter="other" onclick="filterWishlist('other')">
                                <span>عناصر مميزة</span>
                                <span class="filter-count" id="wishCountOther">0</span>
                            </button>
                        </div>

                        <!-- Wishlist Grid -->
                        <div class="wishlist-grid" id="wishlistGrid"></div>
                        
                        <!-- Empty Filter State -->
                        <div id="wishlistEmptyState" style="display: none; text-align: center; padding: 32px 16px; color: #94a3b8; font-size: 13px;">
                            <div style="font-size: 28px; margin-bottom: 6px;">✨</div>
                            <div>لا توجد عناصر مطابقة في هذا التصنيف.</div>
                        </div>
                    </div>
                </div>"""

if old_wishlist_card in content:
    content = content.replace(old_wishlist_card, new_wishlist_card, 1)
    print("3. Added Wishlist filter bar and empty state!")
else:
    print("Warning: old_wishlist_card not found!")

# 4. Add CSS for wish-filter-pill
wish_css_target = """.wishlist-grid {"""
wish_new_css = """.wish-filter-pill {
            background: rgba(15, 23, 42, 0.7);
            border: 1px solid rgba(255, 255, 255, 0.1);
            color: #94a3b8;
            padding: 6px 14px;
            border-radius: 20px;
            font-size: 12px;
            font-weight: 700;
            cursor: pointer;
            display: inline-flex;
            align-items: center;
            gap: 6px;
            transition: all 0.2s ease;
            font-family: inherit;
        }

        .wish-filter-pill:hover {
            color: #fff;
            border-color: rgba(255, 255, 255, 0.25);
            background: rgba(30, 41, 59, 0.8);
        }

        .wish-filter-pill.active {
            background: rgba(245, 158, 11, 0.15);
            border-color: #f59e0b;
            color: #fbbf24;
        }

        .wish-filter-pill .filter-count {
            background: rgba(0, 0, 0, 0.35);
            padding: 2px 7px;
            border-radius: 10px;
            font-size: 11px;
            font-weight: 800;
        }

        .wish-filter-pill.active .filter-count {
            background: rgba(245, 158, 11, 0.3);
            color: #fff;
        }

        .wishlist-grid {"""

if wish_css_target in content:
    content = content.replace(wish_css_target, wish_new_css, 1)
    print("4. Added CSS for wish filter pills!")
else:
    print("Warning: wish_css_target not found!")

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)

print("HTML template updated successfully!")
