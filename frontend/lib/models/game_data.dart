import 'game.dart';

class GameData {
  // Map game name (lowercase) to a currency icon URL
  static String getCurrencyIconPath(String gameName) {
    final name = gameName.trim().toLowerCase();
    switch (name) {
      case 'free fire':
        return 'https://img.icons8.com/fluency/96/diamond.png';
      case 'mobile legends':
      case 'mlbb':
        return 'https://img.icons8.com/fluency/96/diamond.png';
      case 'valorant':
        return 'https://img.icons8.com/fluency/96/gemstone.png';
      case 'genshin impact':
      case 'genshin':
        return 'https://img.icons8.com/color/96/gemstone.png';
      case 'pubg mobile':
      case 'pubg':
        // Example using a local asset; user can replace with real asset path.
        return 'assets/images/uc_icon.png';
      case 'call of duty':
      case 'call of duty mobile':
      case 'cod':
        return 'https://img.icons8.com/fluency/96/coin.png';
      case 'roblox':
        return 'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c7/Robux_2019_Logo_gold.svg/120px-Robux_2019_Logo_gold.svg.png';
      case 'fortnite':
        return 'https://upload.wikimedia.org/wikipedia/commons/thumb/5/52/V-Bucks.png/120px-V-Bucks.png';
      default:
        return 'https://img.icons8.com/fluency/96/diamond.png';
    }
  }
  // Packages are now provided directly from the API.
  static List<PackageModel>? getPackagesFor(String gameName) {
    return null;
  }
}
