import 'package:flutter/services.dart';

import '../architecture/log.dart';
import '../architecture/result.dart';
import '../native/url_launcher_port.dart';

/// Why [SafeLauncher] did not open a link.
enum LinkRefusal {
  /// The scheme isn't allowed for this call, or never is (`intent:`,
  /// `javascript:`, `file:`, `content:`, `data:`…).
  scheme,

  /// A `tel:` or `sms:` target holding `*`, `#`, `,`, `;`, `p` or `w`: a
  /// phone service code (it can change settings or wipe a phone). The caller
  /// shows a danger warning with Copy only.
  serviceCode,

  /// No scheme, or a web link without a host.
  malformed,

  /// An untrusted link and no way to ask the user ([SafeLauncher] was built
  /// without a `confirm` callback).
  unconfirmed,

  /// The user said no on the confirm step.
  declined,
}

/// [SafeLauncher] refused a link before it reached any other app.
final class LinkRefused implements Exception {
  const LinkRefused(this.reason);

  final LinkRefusal reason;

  @override
  String toString() => 'LinkRefused(${reason.name})';
}

/// The link passed every check but no app on the phone opened it.
final class LinkNotOpened implements Exception {
  const LinkNotOpened();

  @override
  String toString() => 'LinkNotOpened()';
}

/// Shows the user an untrusted link (its full address) and says whether they
/// want to open it. Returns false when they don't.
typedef LinkConfirmer = Future<bool> Function(Uri uri);

/// The only way serenityapps open a link (ENGINEERING §14, PLATFORM §7.7).
///
/// Links always open in another app. Only [defaultSchemes] open unless a
/// call allows some of [optionalSchemes]; every other scheme is refused,
/// whatever the call passes. Phone service codes are refused too.
class SafeLauncher {
  /// [confirm] shows the confirm step for untrusted links (PLT-25 adds core's
  /// own sheet with `UrlInspector` warnings).
  SafeLauncher({
    UrlLauncherPort port = const UrlLauncherPluginPort(),
    LinkConfirmer? confirm,
  }) : _port = port,
       _confirm = confirm;

  /// Allowed unless a call narrows them.
  static const Set<String> defaultSchemes = {'https', 'market', 'mailto'};

  /// The only schemes a call may add through `allowedSchemes`.
  static const Set<String> optionalSchemes = {'http', 'tel', 'sms', 'geo'};

  final UrlLauncherPort _port;
  final LinkConfirmer? _confirm;

  /// The refusal [open] would give [uri] before any confirm step, or null
  /// when it passes. Lets a screen choose between Open and Copy only.
  static LinkRefusal? check(
    Uri uri, {
    Set<String> allowedSchemes = defaultSchemes,
  }) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme.isEmpty) return LinkRefusal.malformed;
    final permitted =
        (defaultSchemes.contains(scheme) || optionalSchemes.contains(scheme)) &&
        allowedSchemes.map((s) => s.toLowerCase()).contains(scheme);
    if (!permitted) return LinkRefusal.scheme;
    if (isServiceCode(uri)) return LinkRefusal.serviceCode;
    if ((scheme == 'https' || scheme == 'http') && uri.host.isEmpty) {
      return LinkRefusal.malformed;
    }
    return null;
  }

  /// True for a `tel:` or `sms:` link whose target holds `*`, `#`, `,`, `;`,
  /// `p` or `w`, in any case and percent-encoded or not.
  static bool isServiceCode(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'tel' && scheme != 'sms') return false;
    // An unencoded '#' starts the fragment, so a fragment is a '#' too. For
    // tel the query is part of the target; for sms it holds the message body.
    if (uri.hasFragment) return true;
    final target = Uri.decodeComponent(
      scheme == 'tel' && uri.hasQuery ? '${uri.path}?${uri.query}' : uri.path,
    ).toLowerCase();
    return target.contains(RegExp('[*#,;pw]'));
  }

  /// Opens [uri] in another app.
  ///
  /// [untrusted] is for links from outside data (a scanned code, a pasted or
  /// imported text): the user confirms first, unless the caller already
  /// showed an equivalent step and passes [confirmed].
  Future<Result<void>> open(
    Uri uri, {
    bool untrusted = false,
    Set<String> allowedSchemes = defaultSchemes,
    bool confirmed = false,
  }) async {
    final refusal = check(uri, allowedSchemes: allowedSchemes);
    if (refusal != null) return _refuse(refusal, uri);
    if (untrusted && !confirmed) {
      final confirm = _confirm;
      if (confirm == null) return _refuse(LinkRefusal.unconfirmed, uri);
      if (!await confirm(uri)) return _refuse(LinkRefusal.declined, uri);
    }
    try {
      if (await _port.launch(uri)) return const Result.ok(null);
      Log.info('No app opened a ${_schemeForLog(uri)} link');
      return const Result.error(LinkNotOpened());
    } on PlatformException catch (e, s) {
      Log.warn('Opening a ${_schemeForLog(uri)} link failed', e, s);
      return Result.error(e, s);
    }
  }

  Result<void> _refuse(LinkRefusal reason, Uri uri) {
    Log.info('Link refused (${reason.name}), scheme ${_schemeForLog(uri)}');
    return Result.error(LinkRefused(reason));
  }

  // Links are user content: the log names a known scheme, never the address.
  static String _schemeForLog(Uri uri) {
    final scheme = uri.scheme.toLowerCase();
    return defaultSchemes.contains(scheme) || optionalSchemes.contains(scheme)
        ? scheme
        : 'other';
  }
}

/// Port over url_launcher. Only `SafeLauncher` calls it.
abstract interface class UrlLauncherPort {
  /// Opens [uri] in another app; false when no app took it.
  Future<bool> launch(Uri uri);
}
