import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:serenity_ui/serenity_ui.dart';

import '../architecture/log.dart';
import '../architecture/result.dart';
import '../l10n/core_localizations.dart';
import 'settings_screen.dart';
import 'shell_page.dart';

/// One third-party asset credit from `assets/third_party_assets.json`, which
/// `serenity_tool sync` generates from the app's `ASSETS.yaml` (PLATFORM §6).
@immutable
final class ThirdPartyAsset {
  const ThirdPartyAsset({
    required this.title,
    required this.author,
    required this.licence,
    this.sourceUrl,
  });

  final String title;
  final String author;

  /// An SPDX expression, e.g. `CC0-1.0`.
  final String licence;
  final Uri? sourceUrl;

  /// Parses the JSON list `[{"title", "author", "licence", "source_url"}]`.
  /// Entries that miss a field are skipped and logged; text that isn't a
  /// JSON list gives no entries.
  static List<ThirdPartyAsset> parseList(String json) {
    final Object? decoded;
    try {
      decoded = jsonDecode(json);
    } on FormatException catch (e) {
      Log.warn('third_party_assets.json is not JSON', e);
      return const [];
    }
    if (decoded is! List<Object?>) {
      Log.warn('third_party_assets.json is not a list');
      return const [];
    }
    final out = <ThirdPartyAsset>[];
    for (final entry in decoded) {
      if (entry case {
        'title': final String title,
        'author': final String author,
        'licence': final String licence,
      }) {
        final source = (entry as Map<String, Object?>)['source_url'];
        out.add(
          ThirdPartyAsset(
            title: title,
            author: author,
            licence: licence,
            sourceUrl: source is String ? Uri.tryParse(source) : null,
          ),
        );
      } else {
        Log.warn('Skipped a third_party_assets.json entry without all fields');
      }
    }
    return out;
  }
}

/// Where the licences page reads from; the defaults are Flutter's
/// [LicenseRegistry] and the app's `assets/third_party_assets.json`.
@immutable
final class LicenceSources {
  const LicenceSources({
    this.packages = registryLicences,
    this.assets = bundledAssetCredits,
  });

  final Stream<LicenseEntry> Function() packages;
  final Future<List<ThirdPartyAsset>> Function() assets;

  /// Every licence registered with Flutter (packages and the engine).
  static Stream<LicenseEntry> registryLicences() => LicenseRegistry.licenses;

  /// The asset credits in [bundle] (the app's [rootBundle] by default);
  /// none when the file doesn't exist.
  static Future<List<ThirdPartyAsset>> bundledAssetCredits([
    AssetBundle? bundle,
  ]) async {
    bundle ??= rootBundle;
    try {
      final json = await bundle.loadString('assets/third_party_assets.json');
      return ThirdPartyAsset.parseList(json);
    } on FlutterError {
      return const []; // The app has no third-party assets.
    }
  }
}

/// The licence paragraphs of one package, merged from every entry naming it.
typedef _PackageLicences = Map<String, List<List<LicenseParagraph>>>;

/// Open-source licences: the app's third-party assets (title, author,
/// licence, source), then every software package, each opening its licence
/// text.
class LicencesScreen extends StatefulWidget {
  const LicencesScreen({super.key, required this.services});

  final ShellServices services;

  @override
  State<LicencesScreen> createState() => _LicencesScreenState();
}

class _LicencesScreenState extends State<LicencesScreen> {
  late final Future<(List<ThirdPartyAsset>, _PackageLicences)> _load = _read();

  Future<(List<ThirdPartyAsset>, _PackageLicences)> _read() async {
    final sources = widget.services.licences;
    final packages = <String, List<List<LicenseParagraph>>>{};
    await for (final entry in sources.packages()) {
      final paragraphs = entry.paragraphs.toList();
      for (final p in entry.packages) {
        (packages[p] ??= []).add(paragraphs);
      }
    }
    final sorted = Map.fromEntries(
      packages.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
    return (await sources.assets(), sorted);
  }

  Future<void> _open(Uri uri) async {
    final opened = await widget.services.launcher.open(uri);
    if (opened is Error<void> && mounted) {
      await announcePolitely(context, CoreLocalizations.of(context).linkFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = CoreLocalizations.of(context);
    return ShellPage(
      title: l.openSourceLicences,
      body: FutureBuilder(
        future: _load,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data == null) {
            return ShellParagraph(l.licencesLoading, muted: true);
          }
          final (assets, packages) = data;
          return ListView(
            children: [
              if (assets.isNotEmpty) ...[
                SectionHeader(title: l.licencesAssets),
                for (final a in assets)
                  if (a.sourceUrl case final source?)
                    SettingsRow.link(
                      title: a.title,
                      subtitle: l.assetCredit(a.author, a.licence),
                      external: true,
                      onTap: () => _open(source),
                    )
                  else
                    SettingsRow.value(
                      title: a.title,
                      value: l.assetCredit(a.author, a.licence),
                    ),
              ],
              SectionHeader(title: l.licencesPackages),
              for (final e in packages.entries)
                SettingsRow.link(
                  title: e.key,
                  onTap: () => pushShellPage(
                    context,
                    _LicenceTextScreen(package: e.key, licences: e.value),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _LicenceTextScreen extends StatelessWidget {
  const _LicenceTextScreen({required this.package, required this.licences});

  final String package;
  final List<List<LicenseParagraph>> licences;

  @override
  Widget build(BuildContext context) {
    final theme = SerenityTheme.of(context);
    final style = theme.typography.caption.copyWith(
      color: theme.colors.onSurface,
    );
    return ShellPage(
      title: package,
      body: ListView(
        padding: const EdgeInsets.all(SerenitySpacing.m),
        children: [
          for (final (i, paragraphs) in licences.indexed) ...[
            if (i > 0) const SizedBox(height: SerenitySpacing.l),
            for (final p in paragraphs)
              Padding(
                padding: EdgeInsetsDirectional.only(
                  start: p.indent == LicenseParagraph.centeredIndent
                      ? 0
                      : SerenitySpacing.m * p.indent,
                  bottom: SerenitySpacing.s,
                ),
                child: Text(
                  p.text,
                  style: style,
                  textAlign: p.indent == LicenseParagraph.centeredIndent
                      ? TextAlign.center
                      : TextAlign.start,
                ),
              ),
          ],
        ],
      ),
    );
  }
}
