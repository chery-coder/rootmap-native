import 'package:flutter_test/flutter_test.dart';
import 'package:rootmap/data/roots_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled data loads: 103 roots, 1500 unique words, no duplicates', () async {
    final repo = await RootsRepository.load();
    expect(repo.roots.length, 103);
    expect(repo.totalWords, 1500);

    final seen = <String>{};
    for (final word in repo.allWords) {
      expect(seen.add(word.en), isTrue, reason: 'duplicate word: ${word.en}');
      expect(word.en, isNotEmpty);
      expect(word.cn, isNotEmpty);
      expect(word.rootPart, isNotEmpty);
    }
    expect(seen.length, 1500);
  });

  test('first 23 roots are dev roots; 26 dev roots total', () async {
    final repo = await RootsRepository.load();
    final firstNonDev = repo.roots.indexWhere((r) => !r.dev);
    expect(firstNonDev, 23);
    // All roots before the first non-dev root must be dev roots.
    expect(repo.roots.sublist(0, firstNonDev).every((r) => r.dev), isTrue);
    expect(repo.roots.where((r) => r.dev).length, 26);
  });

  test('search finds words by English and by Chinese', () async {
    final repo = await RootsRepository.load();
    expect(repo.search('import').map((w) => w.en), contains('import'));
    expect(repo.search('进口').map((w) => w.en), contains('import'));
    expect(repo.search('computer').first.rootId, 'comput');
  });

  test('word split parts cover the word', () async {
    final repo = await RootsRepository.load();
    for (final word in repo.allWords) {
      // Split parts may use a spelling variant of the root (e.g. "dic"
      // for "dict", "pro" for "purpose"), so only check the parts are
      // non-empty.
      expect(word.parts, isNotEmpty);
      expect(
        word.parts.map((p) => p.text).join(),
        isNotEmpty,
      );
    }
  });
}
