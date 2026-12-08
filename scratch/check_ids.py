import re

with open('backend/dashboard/templates/dashboard/free_fire_check.html', 'r', encoding='utf-8') as f:
    content = f.read()

# Check JS section
script_match = re.search(r'<script>(.*)</script>', content, re.DOTALL)
if script_match:
    js = script_match.group(1)
    ids_to_check = [
        'aiRoastText', 'aiDynamicTitleText', 'aiStatusNoteWrap', 'aiStatusNoteText',
        'dripScoreVal', 'dripRankTitle', 'dripQuoteText',
        'tryhardDominance', 'barTryhardPart', 'barCamperPart', 'tryhardPercentText', 'camperPercentText',
        'auraScoreVal', 'auraRankTitle', 'auraChipsWrap',
        'mbtiCode', 'mbtiTitle', 'mbtiWeapon', 'mbtiAdvice',
        'dailyLuckyWeapon', 'dailyDropZone', 'dailyTipText',
        'resLevel', 'resExpText', 'resLikes', 'resRegion', 'resRegionCode', 'resAccountAge', 'resCreatedDate', 'resLastLogin', 'resCreditScore',
        'resBrRankImg', 'resBrRankTitle', 'resBrPoints', 'resBrMaxRank',
        'resCsRankImg', 'resCsRankTitle', 'resCsPoints', 'resCsMaxRank',
        'charHeroImg', 'charHeroName', 'charHeroId', 'clothesCount', 'wardrobeSlotsGrid', 'loadoutGrid',
        'combatStatsSection', 'panelSquad', 'panelDuo', 'panelSolo', 'panelCs',
        'wishlistSection', 'wishlistCount', 'wishlistGrid',
        'passesSection', 'passCountOwned', 'passCountUnowned', 'passActivationRate', 'currentPassImg', 'currentPassBadges', 'currentPassStatus',
        'booyahPassList', 'elitePassList',
        'resGuildName', 'resGuildId', 'resGuildLevel', 'resGuildMembers', 'resGuildCaptain',
        'resPetImg', 'resPetName', 'resPetLevel', 'resPetExp', 'resBio'
    ]
    for element_id in ids_to_check:
        count = js.count(element_id)
        if count == 0:
            print(f'Warning: {element_id} not referenced in JS!')
        else:
            print(f'OK: {element_id} found in JS ({count} times)')
