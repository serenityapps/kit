import 'dart:convert';
import 'dart:io';

import '../args.dart';
import '../check/check.dart';
import '../files.dart';
import '../finding.dart';
import '../kit.dart';
import '../lockfile.dart';
import '../sync/derive.dart' show sellsThroughStores;
import '../sync/plan.dart';
import '../sync/render.dart';
import '../sync/sync_command.dart' show absolute;

const listingPath = 'store/listing.yaml';
const reviewNotePath = 'store/review-note.md';

/// Store limits, verified 2026-12-26 against the stores' help pages:
/// Play title 30, short description 80, full description 4000 characters
/// (support.google.com/googleplay/android-developer/answer/13393723); App
/// Store name 2–30 and subtitle 30 characters (App Store Connect Help, app
/// information), description 4000 characters and keywords 100 **bytes**,
/// each keyword longer than two characters (App Store Connect Help, platform
/// version information).
const playTitleMax = 30;
const playShortMax = 80;
const playFullMax = 4000;
const appStoreNameMax = 30;
const appStoreSubtitleMax = 30;
const appStoreKeywordsMaxBytes = 100;
const appStoreDescriptionMax = 4000;

/// Words a title or subtitle may not contain (critic CR-11; Apple 2.3.7,
/// Play metadata policy), matched as whole words after case and accent
/// folding.
const bannedTitleWords = [
  'no ads',
  'ad-free',
  'ad free',
  'free',
  'private',
  'sem anúncios',
  'sem propaganda',
  'grátis',
  'sin anuncios',
  'gratis',
  'privado',
  'privada',
];

/// The kit's store table, `templates/store/store.yaml`.
class StoreTable {
  StoreTable._(
    this.dir,
    this.seller,
    this.locales,
    this.orgBlock,
    this.orgBlockBilling,
    this.orgBlockBillingPlay,
  );

  /// Reads the table of the kit at [kitDir].
  factory StoreTable.load(String kitDir) {
    final dir = join(kitDir, 'templates/store');
    final path = join(dir, 'store.yaml');
    final y = readYamlMap(path);
    return StoreTable._(
      dir,
      stringAt(y, 'seller', path),
      {
        for (final e in mapAt(y, 'locales', path).entries)
          e.key: (
            play: stringAt(_map(e.value, path), 'play', '$path ${e.key}'),
            appStore: stringAt(
              _map(e.value, path),
              'appstore',
              '$path ${e.key}',
            ),
          ),
      },
      _blocks(y, 'org_block', path),
      _blocks(y, 'org_block_billing', path),
      _blocks(y, 'org_block_billing_play', path),
    );
  }

  static Map<String, String> _blocks(
    Map<String, Object?> y,
    String key,
    String path,
  ) => {for (final e in mapAt(y, key, path).entries) e.key: e.value.toString()};

  /// Whether the kit at [kitDir] has a store table.
  static bool exists(String kitDir) =>
      File(join(kitDir, 'templates/store/store.yaml')).existsSync();

  final String dir;
  final String seller;
  final Map<String, ({String play, String appStore})> locales;

  /// Locale → org block of an app that sells nothing (no `serenity_billing`).
  final Map<String, String> orgBlock;

  /// Locale → org block of a `serenity_billing` app's App Store listing.
  final Map<String, String> orgBlockBilling;

  /// Locale → org block of a `serenity_billing` app's Play listing, whose
  /// data line names Google Play's billing library (kit ADR 0008).
  final Map<String, String> orgBlockBillingPlay;
}

Map<String, Object?> _map(Object? v, String where) {
  if (v is Map<String, Object?>) return v;
  throw ToolException('$where: every locale entry must be a map');
}

/// One locale of `store/listing.yaml`.
class LocaleListing {
  LocaleListing({
    required this.title,
    required this.short,
    required this.full,
    this.subtitle,
    this.keywords,
  });

  final String title;
  final String short;
  final String full;
  final String? subtitle;
  final String? keywords;
}

/// An app's `store/listing.yaml`: `stores` (default play and appstore),
/// `review_line` (App Review note, App Store apps), and one map per locale
/// with `title`, `short`, `full` and, for the App Store, optional `subtitle`
/// and `keywords`.
class Listing {
  Listing._(this.stores, this.reviewLine, this.locales);

  factory Listing.read(String projectDir, List<String> appLocales) {
    final path = join(projectDir, listingPath);
    final y = readYamlMap(path);
    final stores = [for (final s in listAt(y, 'stores', path)) s.toString()];
    for (final s in stores) {
      if (s != 'play' && s != 'appstore') {
        throw ToolException('$path: stores are play and appstore, not "$s"');
      }
    }
    String? text(Map<String, Object?> m, String key) =>
        m[key]?.toString().trim();
    return Listing._(
      stores.isEmpty ? const ['play', 'appstore'] : stores,
      text(y, 'review_line'),
      {
        for (final l in appLocales)
          l: () {
            final m = mapAt(y, l, path);
            if (m.isEmpty) throw ToolException('$path: no `$l` listing');
            final where = '$path $l';
            return LocaleListing(
              title: stringAt(m, 'title', where).trim(),
              short: stringAt(m, 'short', where).trim(),
              full: stringAt(m, 'full', where).trim(),
              subtitle: text(m, 'subtitle'),
              keywords: text(m, 'keywords'),
            );
          }(),
      },
    );
  }

  final List<String> stores;
  final String? reviewLine;
  final Map<String, LocaleListing> locales;

  bool get play => stores.contains('play');
  bool get appStore => stores.contains('appstore');
}

/// The listing's length and title findings, and the files `store` writes.
typedef StorePlan = ({List<Finding> findings, List<PlannedFile> files});

/// Plans `serenity_tool store` for the app at [projectDir] with the kit
/// table at [kitDir].
StorePlan planStore(String projectDir, String kitDir, String app) {
  final table = StoreTable.load(kitDir);
  final serenity = readYamlMap(join(projectDir, 'serenity.yaml'));
  final appLocales = [
    for (final l in listAt(serenity, 'locales', 'serenity.yaml')) l.toString(),
  ];
  final listing = Listing.read(projectDir, appLocales);
  final values = {'app.repo': app, 'seller': table.seller};
  final lockPath = join(projectDir, 'pubspec.lock');
  final billing =
      File(lockPath).existsSync() && sellsThroughStores(readLock(lockPath));
  final findings = <Finding>[];
  final files = <PlannedFile>[];
  void limit(String locale, String field, String text, int max) {
    final n = text.runes.length;
    if (n > max) {
      findings.add(
        Finding(
          'store-length',
          '$locale $field is $n characters, the limit is $max',
        ),
      );
    }
  }

  for (final MapEntry(key: locale, value: l) in listing.locales.entries) {
    final folders = table.locales[locale];
    final org = table.orgBlock[locale];
    if (folders == null || org == null) {
      throw ToolException(
        'kit templates/store/store.yaml has no locale "$locale" '
        '(locales and org_block)',
      );
    }
    // The org block per store (kit ADR 0008): an app that sells nothing gets
    // org_block; a billing app's Play listing names Google Play's billing
    // library, its App Store listing doesn't.
    String full({required bool play}) {
      final (key, blocks) = !billing
          ? ('org_block', table.orgBlock)
          : play
          ? ('org_block_billing_play', table.orgBlockBillingPlay)
          : ('org_block_billing', table.orgBlockBilling);
      final block = blocks[locale];
      if (block == null) {
        throw ToolException(
          'kit templates/store/store.yaml has no $key.$locale',
        );
      }
      return '${l.full}\n\n'
          '${render(block, values, '${table.dir}/store.yaml $key.$locale')}';
    }

    for (final (field, text) in [
      ('title', l.title),
      ('subtitle', l.subtitle),
    ]) {
      final word = _bannedWord(text);
      if (word != null) {
        findings.add(
          Finding(
            'store-title',
            '$locale $field "$text" contains "$word"; promotional words go '
                'in the description (PLATFORM §7.6)',
          ),
        );
      }
    }
    if (listing.play) {
      limit(locale, 'title (Play)', l.title, playTitleMax);
      limit(locale, 'short', l.short, playShortMax);
      final playFull = full(play: true);
      limit(
        locale,
        'full description (Play, with the org block)',
        playFull,
        playFullMax,
      );
      final dir = 'fastlane/metadata/android/${folders.play}';
      files.addAll([
        PlannedFile('$dir/title.txt', l.title),
        PlannedFile('$dir/short_description.txt', l.short),
        PlannedFile('$dir/full_description.txt', playFull),
      ]);
    }
    if (listing.appStore) {
      limit(locale, 'name (App Store)', l.title, appStoreNameMax);
      if (l.title.runes.length < 2) {
        findings.add(
          Finding('store-length', '$locale name needs at least 2 characters'),
        );
      }
      limit(locale, 'subtitle', l.subtitle ?? '', appStoreSubtitleMax);
      final appStoreFull = full(play: false);
      limit(
        locale,
        'description (App Store, with the org block)',
        appStoreFull,
        appStoreDescriptionMax,
      );
      final keywords = l.keywords;
      if (keywords != null) {
        final bytes = utf8.encode(keywords).length;
        if (bytes > appStoreKeywordsMaxBytes) {
          findings.add(
            Finding(
              'store-length',
              '$locale keywords are $bytes bytes (UTF-8), the limit is '
                  '$appStoreKeywordsMaxBytes',
            ),
          );
        }
        for (final k in keywords.split(',').map((k) => k.trim())) {
          if (k.runes.length <= 2) {
            findings.add(
              Finding(
                'store-length',
                '$locale keyword "$k" must be longer than two characters',
              ),
            );
          }
        }
      }
      final dir = 'fastlane/metadata/ios/${folders.appStore}';
      files.addAll([
        PlannedFile('$dir/name.txt', l.title),
        if (l.subtitle != null) PlannedFile('$dir/subtitle.txt', l.subtitle),
        if (keywords != null) PlannedFile('$dir/keywords.txt', keywords),
        PlannedFile('$dir/description.txt', appStoreFull),
      ]);
    }
  }
  if (listing.appStore) {
    final line = listing.reviewLine;
    if (line == null || line.isEmpty) {
      findings.add(
        const Finding(
          'store-review-note',
          'store/listing.yaml has no review_line: the App Review note needs '
              'the app-specific line (PLATFORM §7.12)',
        ),
      );
    } else {
      files.add(
        PlannedFile(
          reviewNotePath,
          render(File(join(table.dir, 'review-note.md')).readAsStringSync(), {
            ...values,
            'review_line': line,
          }, '${table.dir}/review-note.md'),
        ),
      );
    }
  }
  return (findings: findings, files: files);
}

const _fold = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', //
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n',
};

/// Lower case without accents.
String fold(String s) =>
    [for (final c in s.toLowerCase().split('')) _fold[c] ?? c].join();

String? _bannedWord(String? text) {
  if (text == null) return null;
  final t = fold(text);
  for (final w in bannedTitleWords) {
    if (RegExp('(^|[^a-z0-9])${RegExp.escape(fold(w))}(\$|[^a-z0-9])')
        .hasMatch(t)) {
      return w;
    }
  }
  return null;
}

/// `check`: the listing's findings and generated files that differ, when the
/// app has `store/listing.yaml` and the kit a store table.
List<Finding> storeListing(Project project, KitRules rules, String app) {
  if (!File(join(project.dir, listingPath)).existsSync() ||
      !StoreTable.exists(rules.dir)) {
    return const [];
  }
  try {
    final plan = planStore(project.dir, rules.dir, app);
    return [
      ...plan.findings,
      for (final path in differing(project.dir, plan.files))
        Finding(
          'store-file',
          '$path differs from what `serenity_tool store` writes; run it',
        ),
    ];
  } on ToolException catch (e) {
    return [Finding('store', e.message)];
  }
}

/// `serenity_tool store` (PLATFORM §7.6): checks the listing and writes the
/// fastlane metadata and the App Review note. Returns the exit code.
int runStore(List<String> raw, StringSink out, String cwd) {
  final a = Args.parse(raw, options: {'project', 'kit-dir', 'app'});
  if (a.rest.isNotEmpty) throw UsageException('unexpected "${a.rest.first}"');
  final project = Project(absolute(a.options['project'] ?? cwd, cwd));
  final kitDir = a.options['kit-dir'] != null
      ? absolute(a.options['kit-dir']!, cwd)
      : locateKit(project.dir);
  final plan = planStore(
    project.dir,
    kitDir,
    a.options['app'] ?? project.appId,
  );
  if (plan.findings.isNotEmpty) {
    for (final f in plan.findings) {
      out.writeln('  FAIL $f');
    }
    out.writeln(
      'serenity_tool store: ${plan.findings.length} problem(s); nothing '
      'written',
    );
    return 1;
  }
  final changed = applyPlan(project.dir, plan.files);
  for (final c in changed) {
    out.writeln('  wrote $c');
  }
  out.writeln(
    changed.isEmpty
        ? 'serenity_tool store: up to date'
        : 'serenity_tool store: ${changed.length} file(s) written',
  );
  return 0;
}
