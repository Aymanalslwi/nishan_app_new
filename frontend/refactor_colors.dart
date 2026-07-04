import 'dart:io';

void main() {
  final directories = [
    Directory('lib/screens'),
    Directory('lib/widgets'),
  ];

  for (final dir in directories) {
    if (!dir.existsSync()) continue;
    
    final files = dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
    
    for (final file in files) {
      String content = file.readAsStringSync();
      bool changed = false;

      // Replace AppColors.primaryGradient
      if (content.contains('AppColors.primaryGradient')) {
        content = content.replaceAll('AppColors.primaryGradient', 'context.dynamicPrimaryGradient');
        changed = true;
      }

      // Replace AppColors.primary
      if (content.contains('AppColors.primary')) {
        content = content.replaceAll('AppColors.primary,', 'context.dynamicPrimary,');
        content = content.replaceAll('AppColors.primary)', 'context.dynamicPrimary)');
        content = content.replaceAll('AppColors.primary.', 'context.dynamicPrimary.');
        content = content.replaceAll('AppColors.primary ', 'context.dynamicPrimary ');
        content = content.replaceAll('AppColors.primary;', 'context.dynamicPrimary;');
        content = content.replaceAll('= AppColors.primary', '= context.dynamicPrimary');
        content = content.replaceAll('? AppColors.primary', '? context.dynamicPrimary');
        content = content.replaceAll(': AppColors.primary', ': context.dynamicPrimary');
        
        // Remove 'const ' if it precedes context.dynamicPrimary
        content = content.replaceAll('const activeColor = context.dynamicPrimary;', 'final activeColor = context.dynamicPrimary;');
        content = content.replaceAll('const Color activeColor = context.dynamicPrimary;', 'final Color activeColor = context.dynamicPrimary;');
        
        changed = true;
      }

      if (changed) {
        // Ensure ThemeColorsExt is imported if not already
        if (!content.contains('app_colors.dart') && !content.contains('app_theme.dart')) {
          final importStr = "import '../utils/app_theme.dart';\n";
          // Try to insert after the last import
          final lines = content.split('\n');
          int lastImport = -1;
          for (int i = 0; i < lines.length; i++) {
            if (lines[i].startsWith('import ')) lastImport = i;
          }
          if (lastImport != -1) {
            lines.insert(lastImport + 1, importStr);
            content = lines.join('\n');
          } else {
            content = importStr + content;
          }
        }

        file.writeAsStringSync(content);
        print('Updated: ${file.path}');
      }
    }
  }
}
