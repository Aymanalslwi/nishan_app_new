import 'dart:io';

void main() {
  final dir = Directory('lib');
  final files = dir.listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
  
  final arabicRegex = RegExp(r'[\u0600-\u06FF]+');
  
  for (var file in files) {
    final lines = file.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      var line = lines[i];
      final commentIdx = line.indexOf('//');
      if (commentIdx != -1) {
        line = line.substring(0, commentIdx);
      }
      final starCommentIdx = line.indexOf('/*');
      if (starCommentIdx != -1) {
          line = line.substring(0, starCommentIdx);
      }
      final tripleSlash = line.indexOf('///');
      if (tripleSlash != -1) {
          line = line.substring(0, tripleSlash);
      }
      if (arabicRegex.hasMatch(line)) {
        print('${file.path}:${i + 1}: ${line.trim()}');
      }
    }
  }
}
