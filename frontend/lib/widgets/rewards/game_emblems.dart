import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class GameEmblemBadge extends StatelessWidget {
  final String gameKey;
  final Color accentColor;
  final double size;

  const GameEmblemBadge({
    super.key,
    required this.gameKey,
    required this.accentColor,
    this.size = 54,
  });

  @override
  Widget build(BuildContext context) {
    final svg = _svgForGame(gameKey);
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withValues(alpha: 0.28),
            accentColor.withValues(alpha: 0.10),
          ],
        ),
        borderRadius: BorderRadius.circular(size * 0.30),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.22),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: SvgPicture.string(svg),
    );
  }

  static String _svgForGame(String key) {
    switch (key) {
      case 'chess_blitz':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="8" y="8" width="24" height="24" rx="4" fill="#E7D8B9"/>
  <rect x="32" y="8" width="24" height="24" rx="4" fill="#10B981"/>
  <rect x="8" y="32" width="24" height="24" rx="4" fill="#10B981"/>
  <rect x="32" y="32" width="24" height="24" rx="4" fill="#E7D8B9"/>
  <path d="M26 48 H38 L35 28 H38 L36 18 L32 22 L28 18 L26 28 H29 Z" fill="#FFFFFF" stroke="#0F172A" stroke-width="2" stroke-linejoin="round"/>
  <rect x="22" y="48" width="20" height="5" rx="2.5" fill="#FBBF24" stroke="#0F172A" stroke-width="1.5"/>
</svg>''';
      case 'billiards_pro':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="6" y="10" width="52" height="44" rx="10" fill="#065F46" stroke="#78350F" stroke-width="5"/>
  <circle cx="12" cy="16" r="4" fill="#0F172A"/>
  <circle cx="52" cy="16" r="4" fill="#0F172A"/>
  <circle cx="12" cy="48" r="4" fill="#0F172A"/>
  <circle cx="52" cy="48" r="4" fill="#0F172A"/>
  <circle cx="32" cy="32" r="12" fill="#111827"/>
  <circle cx="32" cy="32" r="6" fill="#FFFFFF"/>
  <text x="32" y="35.5" text-anchor="middle" fill="#111827" font-family="sans-serif" font-weight="900" font-size="9">8</text>
</svg>''';
      case 'carrom_king':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="8" y="8" width="48" height="48" rx="9" fill="#FEF3C7" stroke="#78350F" stroke-width="5"/>
  <circle cx="14" cy="14" r="4" fill="#0F172A"/>
  <circle cx="50" cy="14" r="4" fill="#0F172A"/>
  <circle cx="14" cy="50" r="4" fill="#0F172A"/>
  <circle cx="50" cy="50" r="4" fill="#0F172A"/>
  <circle cx="32" cy="32" r="14" fill="none" stroke="#E11D48" stroke-width="2"/>
  <circle cx="32" cy="32" r="6.5" fill="#E11D48"/>
  <circle cx="24" cy="46" r="5" fill="#FDE047" stroke="#D97706" stroke-width="2"/>
</svg>''';
      case 'archery_pro':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <circle cx="32" cy="32" r="24" fill="#FFFFFF"/>
  <circle cx="32" cy="32" r="18" fill="#3B82F6"/>
  <circle cx="32" cy="32" r="12" fill="#EF4444"/>
  <circle cx="32" cy="32" r="6" fill="#FACC15"/>
  <line x1="34" y1="30" x2="54" y2="10" stroke="#0F172A" stroke-width="3" stroke-linecap="round"/>
  <polygon points="52,6 58,12 52,14" fill="#F59E0B"/>
</svg>''';
      case '2048_rush':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="4" y="4" width="26" height="26" rx="6" fill="#F59E0B"/>
  <rect x="34" y="4" width="26" height="26" rx="6" fill="#FB923C"/>
  <rect x="4" y="34" width="26" height="26" rx="6" fill="#FBBF24"/>
  <rect x="34" y="34" width="26" height="26" rx="6" fill="#D97706"/>
  <text x="17" y="22" text-anchor="middle" fill="#FFF" font-family="sans-serif" font-weight="900" font-size="13">16</text>
  <text x="47" y="22" text-anchor="middle" fill="#FFF" font-family="sans-serif" font-weight="900" font-size="13">32</text>
  <text x="17" y="52" text-anchor="middle" fill="#111827" font-family="sans-serif" font-weight="900" font-size="13">64</text>
  <text x="47" y="52" text-anchor="middle" fill="#FFF" font-family="sans-serif" font-weight="900" font-size="12">2K</text>
</svg>''';
      case 'brick_breaker':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="6" y="8" width="16" height="9" rx="3" fill="#EF4444"/>
  <rect x="24" y="8" width="16" height="9" rx="3" fill="#F59E0B"/>
  <rect x="42" y="8" width="16" height="9" rx="3" fill="#10B981"/>
  <rect x="6" y="20" width="16" height="9" rx="3" fill="#3B82F6"/>
  <rect x="24" y="20" width="16" height="9" rx="3" fill="#8B5CF6"/>
  <circle cx="38" cy="39" r="6" fill="#FBBF24"/>
  <circle cx="36" cy="37" r="2" fill="#FFF"/>
  <rect x="14" y="50" width="36" height="8" rx="4" fill="#38BDF8"/>
</svg>''';
      case 'turbo_dodge':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="12" y="4" width="40" height="56" rx="8" fill="#1E293B"/>
  <line x1="32" y1="8" x2="32" y2="18" stroke="#64748B" stroke-width="3" stroke-linecap="round"/>
  <line x1="32" y1="26" x2="32" y2="36" stroke="#64748B" stroke-width="3" stroke-linecap="round"/>
  <polygon points="21,24 25,10 39,10 43,24" fill="#FEF08A" opacity="0.35"/>
  <rect x="21" y="22" width="22" height="32" rx="7" fill="#10B981"/>
  <rect x="25" y="28" width="14" height="9" rx="3" fill="#0F172A"/>
  <rect x="24" y="49" width="5" height="3" rx="1" fill="#EF4444"/>
  <rect x="35" y="49" width="5" height="3" rx="1" fill="#EF4444"/>
</svg>''';
      case 'memory_flip':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="8" y="14" width="28" height="38" rx="7" fill="#6D28D9" stroke="#C4B5FD" stroke-width="2"/>
  <polygon points="22,26 26,33 22,40 18,33" fill="#DDD6FE"/>
  <rect x="26" y="10" width="30" height="40" rx="7" fill="#A855F7" stroke="#F5F3FF" stroke-width="2"/>
  <polygon points="41,20 44,27 51,28 45,33 47,40 41,36 35,40 37,33 31,28 38,27" fill="#FDE047"/>
</svg>''';
      case 'neon_snake':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <circle cx="48" cy="18" r="8" fill="#F59E0B"/>
  <circle cx="46" cy="16" r="2.5" fill="#FEF3C7"/>
  <path d="M12 46 H30 V30 H44 V26" fill="none" stroke="#22C55E" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/>
  <circle cx="44" cy="24" r="7" fill="#34D399"/>
  <circle cx="42" cy="22" r="1.8" fill="#0F172A"/>
  <circle cx="46" cy="22" r="1.8" fill="#0F172A"/>
</svg>''';
      case 'flappy_hop':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="40" y="4" width="14" height="18" rx="3" fill="#0284C7"/>
  <rect x="38" y="18" width="18" height="6" rx="2" fill="#38BDF8"/>
  <rect x="40" y="42" width="14" height="18" rx="3" fill="#0284C7"/>
  <rect x="38" y="39" width="18" height="6" rx="2" fill="#38BDF8"/>
  <circle cx="24" cy="31" r="13" fill="#FBBF24"/>
  <ellipse cx="19" cy="33" rx="7" ry="5" fill="#FEF3C7"/>
  <circle cx="29" cy="27" r="3.5" fill="#FFF"/>
  <circle cx="30" cy="27" r="1.6" fill="#0F172A"/>
  <polygon points="35,29 44,32 35,35" fill="#F97316"/>
</svg>''';
      case 'block_tetris':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="10" y="10" width="14" height="14" rx="3" fill="#06B6D4"/>
  <rect x="25" y="10" width="14" height="14" rx="3" fill="#06B6D4"/>
  <rect x="40" y="10" width="14" height="14" rx="3" fill="#06B6D4"/>
  <rect x="25" y="25" width="14" height="14" rx="3" fill="#06B6D4"/>
  <rect x="10" y="40" width="14" height="14" rx="3" fill="#A855F7"/>
  <rect x="25" y="40" width="14" height="14" rx="3" fill="#F59E0B"/>
  <rect x="40" y="40" width="14" height="14" rx="3" fill="#F59E0B"/>
</svg>''';
      case 'whack_spark':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <circle cx="32" cy="32" r="24" fill="#F59E0B" opacity="0.2"/>
  <polygon points="36,6 16,35 30,35 26,58 48,27 33,27" fill="#FACC15" stroke="#FEF08A" stroke-width="2" stroke-linejoin="round"/>
</svg>''';
      case 'color_switch_tap':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <path d="M32 8 A24 24 0 0 1 56 32 L44 32 A12 12 0 0 0 32 20 Z" fill="#EF4444"/>
  <path d="M56 32 A24 24 0 0 1 32 56 L32 44 A12 12 0 0 0 44 32 Z" fill="#3B82F6"/>
  <path d="M32 56 A24 24 0 0 1 8 32 L20 32 A12 12 0 0 0 32 44 Z" fill="#22C55E"/>
  <path d="M8 32 A24 24 0 0 1 32 8 L32 20 A12 12 0 0 0 20 32 Z" fill="#F59E0B"/>
  <circle cx="32" cy="32" r="8" fill="#EC4899"/>
</svg>''';
      case 'bubble_pop':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <circle cx="24" cy="24" r="14" fill="#06B6D4"/>
  <circle cx="19" cy="19" r="4" fill="#CFFAFE"/>
  <circle cx="44" cy="28" r="12" fill="#A855F7"/>
  <circle cx="40" cy="24" r="3.5" fill="#F3E8FF"/>
  <circle cx="30" cy="44" r="13" fill="#FB7185"/>
  <circle cx="25" cy="39" r="3.5" fill="#FFE4E6"/>
</svg>''';
      case 'math_blitz':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="8" y="8" width="22" height="22" rx="6" fill="#14B8A6"/>
  <rect x="34" y="8" width="22" height="22" rx="6" fill="#0EA5E9"/>
  <rect x="8" y="34" width="22" height="22" rx="6" fill="#F59E0B"/>
  <rect x="34" y="34" width="22" height="22" rx="6" fill="#8B5CF6"/>
  <text x="19" y="25" text-anchor="middle" fill="#FFF" font-family="sans-serif" font-weight="900" font-size="18">+</text>
  <text x="45" y="25" text-anchor="middle" fill="#FFF" font-family="sans-serif" font-weight="900" font-size="18">×</text>
  <text x="19" y="51" text-anchor="middle" fill="#FFF" font-family="sans-serif" font-weight="900" font-size="18">−</text>
  <text x="45" y="51" text-anchor="middle" fill="#FFF" font-family="sans-serif" font-weight="900" font-size="18">=</text>
</svg>''';
      case 'stack_tower':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="8" y="44" width="48" height="11" rx="4" fill="#F97316"/>
  <rect x="13" y="31" width="38" height="11" rx="4" fill="#FBBF24"/>
  <rect x="18" y="18" width="28" height="11" rx="4" fill="#22C55E"/>
  <rect x="23" y="6" width="22" height="10" rx="4" fill="#38BDF8"/>
</svg>''';
      case 'space_blaster':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <circle cx="15" cy="16" r="6" fill="#F97316"/>
  <polygon points="32,48 25,58 39,58" fill="#FBBF24"/>
  <polygon points="32,8 12,48 32,40 52,48" fill="#38BDF8"/>
  <ellipse cx="32" cy="30" rx="5" ry="9" fill="#E0F2FE"/>
</svg>''';
      case 'simon_echo':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="8" y="8" width="22" height="22" rx="7" fill="#EF4444"/>
  <rect x="34" y="8" width="22" height="22" rx="7" fill="#3B82F6"/>
  <rect x="8" y="34" width="22" height="22" rx="7" fill="#10B981"/>
  <rect x="34" y="34" width="22" height="22" rx="7" fill="#F59E0B"/>
  <circle cx="32" cy="32" r="8" fill="#0F172A" stroke="#FFF" stroke-width="2"/>
</svg>''';
      case 'tic_tac_pro':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <line x1="32" y1="8" x2="32" y2="56" stroke="#64748B" stroke-width="3" stroke-linecap="round"/>
  <line x1="8" y1="32" x2="56" y2="32" stroke="#64748B" stroke-width="3" stroke-linecap="round"/>
  <path d="M12 12 L24 24 M24 12 L12 24" stroke="#38BDF8" stroke-width="5" stroke-linecap="round"/>
  <circle cx="46" cy="46" r="8" fill="none" stroke="#F43F5E" stroke-width="5"/>
  <path d="M40 12 L52 24 M52 12 L40 24" stroke="#38BDF8" stroke-width="5" stroke-linecap="round"/>
</svg>''';
      case 'penalty_kick':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <path d="M10 34 V12 H54 V34" fill="none" stroke="#CBD5E1" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
  <line x1="24" y1="12" x2="24" y2="30" stroke="#94A3B8" stroke-width="1.5"/>
  <line x1="40" y1="12" x2="40" y2="30" stroke="#94A3B8" stroke-width="1.5"/>
  <circle cx="32" cy="44" r="14" fill="#FFFFFF" stroke="#0F172A" stroke-width="2.5"/>
  <polygon points="32,37 38,42 35,49 29,49 26,42" fill="#0F172A"/>
</svg>''';
      case 'air_pong':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="14" y="10" width="36" height="8" rx="4" fill="#F43F5E"/>
  <line x1="8" y1="32" x2="56" y2="32" stroke="#64748B" stroke-width="2" stroke-dasharray="5 5"/>
  <circle cx="38" cy="30" r="6" fill="#FBBF24"/>
  <rect x="14" y="46" width="36" height="8" rx="4" fill="#3B82F6"/>
</svg>''';
      case 'fruit_slice':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <path d="M10 38 A24 24 0 0 0 54 26 Z" fill="#22C55E"/>
  <path d="M15 36 A19 19 0 0 0 49 27 Z" fill="#FB7185"/>
  <circle cx="28" cy="37" r="2" fill="#0F172A"/>
  <circle cx="37" cy="35" r="2" fill="#0F172A"/>
  <line x1="8" y1="48" x2="56" y2="14" stroke="#FACC15" stroke-width="4" stroke-linecap="round"/>
</svg>''';
      case 'mines_safe':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <rect x="10" y="10" width="44" height="44" rx="10" fill="#475569"/>
  <rect x="27" y="16" width="4" height="32" rx="2" fill="#E2E8F0"/>
  <polygon points="31,16 50,24 31,32" fill="#EF4444"/>
  <rect x="20" y="46" width="18" height="5" rx="2" fill="#CBD5E1"/>
</svg>''';
      case 'tap_jump_runner':
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <line x1="6" y1="52" x2="58" y2="52" stroke="#D946EF" stroke-width="4" stroke-linecap="round"/>
  <polygon points="36,52 44,34 52,52" fill="#EF4444"/>
  <rect x="12" y="20" width="20" height="22" rx="6" fill="#E879F9"/>
  <rect x="23" y="26" width="5" height="5" rx="1" fill="#FFF"/>
  <circle cx="48" cy="18" r="7" fill="#FBBF24"/>
</svg>''';
      default:
        return '''
<svg viewBox="0 0 64 64" xmlns="http://www.w3.org/2000/svg">
  <circle cx="32" cy="32" r="22" fill="#3B82F6"/>
  <polygon points="26,22 46,32 26,42" fill="#FFF"/>
</svg>''';
    }
  }
}
