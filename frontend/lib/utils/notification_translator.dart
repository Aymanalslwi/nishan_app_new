class TranslatedNotification {
  final String title;
  final String body;

  TranslatedNotification({required this.title, required this.body});
}

class NotificationTranslator {
  static String _translateName(String arabicName) {
    final nameClean = arabicName.trim().replaceAll(RegExp(r'\s+'), ' ');
    
    const exact = {
      'شحن ببجي موبايل مباشر': 'PUBG Mobile Direct',
      'شحن ببجي موبايل (مباشر)': 'PUBG Mobile Direct',
      'شحن فري فاير مباشر': 'Free Fire Direct',
      'تاكا شات': 'Taka Chat',
      'كرك شات': 'Karak Chat',
      'يوكي شات': 'Yoki Chat',
      'شات روح': 'Rooh Chat',
      'شحن الالعاب': 'Game Top-up',
      'شحن الألعاب': 'Game Top-up',
      'عروض الالعاب': 'Game Offers',
      'عروض الألعاب': 'Game Offers',
      'خصم الباقة': 'Package Discount',
      'عروض الويكند': 'Weekend Offers',
      'خصم الفطر': 'Eid Al-Fitr Discount',
      'تذكرة الدعم': 'Support Ticket',
    };

    if (exact.containsKey(nameClean)) {
      return exact[nameClean]!;
    }

    String result = nameClean;
    
    // Common prefix replacements
    result = result.replaceAll('شحن ', 'Top-up ');
    result = result.replaceAll('ببجي موبايل', 'PUBG Mobile');
    result = result.replaceAll('فري فاير', 'Free Fire');
    result = result.replaceAll('مباشر', 'Direct');
    result = result.replaceAll('شات', 'Chat');
    result = result.replaceAll('لايف', 'Live');
    result = result.replaceAll('اشتراك', 'Subscription');
    result = result.replaceAll('أمريكي', 'US');
    result = result.replaceAll('عالمي', 'Global');
    result = result.replaceAll('سعودي', 'KSA');
    result = result.replaceAll('ألعاب', 'Games');
    result = result.replaceAll('الالعاب', 'Games');
    result = result.replaceAll('الألعاب', 'Games');

    const games = {
      'ببجي': 'PUBG',
      'ب Brawl Stars': 'Brawl Stars',
      'فري فاير': 'Free Fire',
      'وايت آوت سرفايفل': 'Whiteout Survival',
      'أونر أوف كينجز': 'Honor of Kings',
      'سول ستار': 'SoulStar',
      'يوكي': 'Yoki',
      'روكا': 'Roka',
      'ديكا': 'Dika',
      'نوى': 'Nawa',
      'لي سكي': 'LeeSki',
      'عائشة': 'Asha',
      'فوفو': 'Fofo',
      'سما': 'Sama',
      'توكي': 'Toki',
      'شباب': 'Shabab',
      'زفة': 'Zaffa',
      'ميكو': 'Miko',
      'نحكي': 'Nahki',
      'تادا': 'Tada',
      'بوم': 'Boom',
      'روبلوكس': 'Roblox',
      'بيجو': 'Bigo',
      'تانجو': 'Tango',
      'يويو': 'Yoyo',
      'ايمو': 'Imo',
      'بلايستيشن': 'PlayStation',
      'أهلاً': 'Ahlan',
      'هاي': 'Hay',
      'داي': 'Day',
      'كفو': 'Kafu',
      'نوفا': 'Nova',
      'بيلا': 'Beela',
      'ستيم': 'Steam',
      'يلا': 'Yalla',
    };

    games.forEach((key, val) {
      result = result.replaceAll(key, val);
    });

    return result;
  }

  static TranslatedNotification translate(String originalTitle, String originalBody, String locale) {
    if (locale == 'ar') {
      return TranslatedNotification(title: originalTitle, body: originalBody);
    }

    final title = originalTitle.trim();
    final body = originalBody.trim();

    // 1. Order Completed
    if (title == 'تم تنفيذ الشحن!' || title == 'اكتمل طلبك! 🎉') {
      String game = '';
      final reg1 = RegExp(r'تم تنفيذ طلبك لـ (.*?) بنجاح!');
      final reg2 = RegExp(r'تم تنفيذ طلب الشحن الخاص بك للعبة (.*?) بنجاح\.');
      
      var match = reg1.firstMatch(body);
      if (match != null) {
        game = match.group(1) ?? '';
      } else {
        match = reg2.firstMatch(body);
        if (match != null) {
          game = match.group(1) ?? '';
        }
      }
      return TranslatedNotification(
        title: 'Order Completed! 🎉',
        body: game.isNotEmpty
            ? 'Your top-up request for ${_translateName(game)} has been successfully completed.'
            : 'Your top-up request has been successfully completed.',
      );
    }

    // 2. Order Failed
    if (title == 'فشل طلب الشحن') {
      String game = '';
      String amount = '';
      String reason = '';
      final reg = RegExp(r'نعتذر، لم يتم تنفيذ طلبك لـ (.*?)\. تم إرجاع (\d+) نقطة إلى حسابك\.');
      final match = reg.firstMatch(body);
      if (match != null) {
        game = match.group(1) ?? '';
        amount = match.group(2) ?? '';
      }
      final reasonReg = RegExp(r'السبب:\s*(.*)');
      final reasonMatch = reasonReg.firstMatch(body);
      if (reasonMatch != null) {
        reason = reasonMatch.group(1) ?? '';
      }

      String enBody = game.isNotEmpty
          ? 'We apologize, your request for ${_translateName(game)} could not be executed. $amount points have been refunded to your account.'
          : 'We apologize, your request could not be executed. $amount points have been refunded to your account.';
      if (reason.isNotEmpty) {
        enBody += '\nReason: $reason';
      }
      return TranslatedNotification(
        title: 'Top-up Failed',
        body: enBody,
      );
    }

    // 3. Order Rejected
    if (title == 'تم رفض طلبك ❌') {
      String amount = '';
      String reason = '';
      final reg = RegExp(r'تم رفض طلب الشحن وإرجاع (\d+) نقطة لرصيدك\. السبب:\s*(.*)');
      final match = reg.firstMatch(body);
      if (match != null) {
        amount = match.group(1) ?? '';
        reason = match.group(2) ?? '';
      }
      return TranslatedNotification(
        title: 'Order Rejected ❌',
        body: 'Your top-up request was rejected and $amount points were refunded to your balance. Reason: $reason',
      );
    }

    // 4. Support Reply
    if (title == 'رد جديد من الدعم الفني') {
      String subject = '';
      final reg = RegExp(r'تلقيت رداً جديداً على تذكرتك:\s*(.*)');
      final match = reg.firstMatch(body);
      if (match != null) {
        subject = match.group(1) ?? '';
      }
      return TranslatedNotification(
        title: 'New Support Reply',
        body: 'You received a new reply on your ticket: ${_translateName(subject)}',
      );
    }

    // 5. Points Deducted
    if (title == 'خصم نقاط') {
      String points = '';
      String reason = '';
      final reg = RegExp(r'تم خصم (\d+) نقطة من حسابك\. السبب:\s*(.*)');
      final match = reg.firstMatch(body);
      if (match != null) {
        points = match.group(1) ?? '';
        reason = match.group(2) ?? '';
      }
      return TranslatedNotification(
        title: 'Points Deducted',
        body: '$points points have been deducted from your account. Reason: $reason',
      );
    }

    // 6. Points Added
    if (title == 'إضافة نقاط') {
      String points = '';
      String reason = '';
      final reg = RegExp(r'تمت إضافة (\d+) نقطة إلى حسابك\. السبب:\s*(.*)');
      final match = reg.firstMatch(body);
      if (match != null) {
        points = match.group(1) ?? '';
        reason = match.group(2) ?? '';
      }
      return TranslatedNotification(
        title: 'Points Added',
        body: '$points points have been added to your account. Reason: $reason',
      );
    }

    // 7. Account Banned
    if (title == 'حظر حساب') {
      String reason = '';
      final reg = RegExp(r'تم حظر حسابك\. السبب:\s*(.*)');
      final match = reg.firstMatch(body);
      if (match != null) {
        reason = match.group(1) ?? '';
      }
      return TranslatedNotification(
        title: 'Account Banned',
        body: 'Your account has been banned. Reason: $reason',
      );
    }

    // 8. Promotion / Offer notifications
    if (title.startsWith('عرض جديد:') && title.endsWith('🎁')) {
      final promoNameReg = RegExp(r'عرض جديد:\s*(.*?)\s*🎁');
      final promoNameMatch = promoNameReg.firstMatch(title);
      final promoName = promoNameMatch?.group(1) ?? '';
      
      String enBody = body;
      
      final regAll = RegExp(r'تم تفعيل خصم بقيمة (\d+(?:\.\d+)?)% على كافة الباقات والخدمات! سارع بالطلب الآن\.');
      final regPriceRange = RegExp(r'خصم مميز بقيمة (\d+(?:\.\d+)?)% على الباقات التي يتراوح سعرها بين (\d+) و (\d+) نقطة!');
      final regCat = RegExp(r'خصم بقيمة (\d+(?:\.\d+)?)% على الخدمات في قسم:\s*(.*?)\s*!');
      final regGame = RegExp(r'عرض خاص! خصم (\d+(?:\.\d+)?)% على باقات:\s*(.*?)\s*\.');
      final regPkg = RegExp(r'عرض محدود! خصم بقيمة (\d+(?:\.\d+)?)% على باقة:\s*(.*?)\s*\.');
      final regDefault = RegExp(r'تم تفعيل عرض ترويجي جديد بخصم بقيمة (\d+(?:\.\d+)?)%!');

      var m = regAll.firstMatch(body);
      if (m != null) {
        final percent = m.group(1) ?? '';
        enBody = 'A discount of $percent% has been activated on all packages and services! Order now.';
      } else {
        m = regPriceRange.firstMatch(body);
        if (m != null) {
          final percent = m.group(1) ?? '';
          final min = m.group(2) ?? '';
          final max = m.group(3) ?? '';
          enBody = 'A special discount of $percent% on packages priced between $min and $max points!';
        } else {
          m = regCat.firstMatch(body);
          if (m != null) {
            final percent = m.group(1) ?? '';
            final cats = m.group(2) ?? '';
            enBody = 'A discount of $percent% on services in category: ${_translateName(cats)}!';
          } else {
            m = regGame.firstMatch(body);
            if (m != null) {
              final percent = m.group(1) ?? '';
              final games = m.group(2) ?? '';
              enBody = 'Special offer! $percent% discount on packages: ${_translateName(games)}.';
            } else {
              m = regPkg.firstMatch(body);
              if (m != null) {
                final percent = m.group(1) ?? '';
                final pkgs = m.group(2) ?? '';
                enBody = 'Limited offer! $percent% discount on package: ${_translateName(pkgs)}.';
              } else {
                m = regDefault.firstMatch(body);
                if (m != null) {
                  final percent = m.group(1) ?? '';
                  enBody = 'A new promotion has been activated with a discount of $percent%!';
                }
              }
            }
          }
        }
      }

      return TranslatedNotification(
        title: 'New Offer: ${_translateName(promoName)} 🎁',
        body: enBody,
      );
    }

    // Default: return original (covers custom admin broadcasts)
    return TranslatedNotification(title: originalTitle, body: originalBody);
  }
}
