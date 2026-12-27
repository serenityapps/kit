import '../files.dart';
import 'locales.dart' show localePattern;

/// One Android permission, as `serenity.yaml` or a derivation names it.
class AndroidPermission {
  const AndroidPermission(this.name, {this.maxSdk});

  /// Short (`CAMERA`) or full (`android.permission.CAMERA`) name.
  final String name;

  /// `android:maxSdkVersion`, when capped.
  final int? maxSdk;

  /// Full name: short names get the `android.permission.` prefix.
  String get fullName => name.contains('.') ? name : 'android.permission.$name';
}

/// An Android service or receiver: app-owned (`android.components`) or a kit
/// component a key derives.
class AndroidComponent {
  const AndroidComponent({
    required this.kind,
    required this.className,
    this.actions = const [],
    this.fgsType,
  });

  /// Parses one component map; [where] names it in errors.
  factory AndroidComponent.parse(Object? value, String where) {
    if (value is! Map<String, Object?>) {
      throw ToolException('$where: a component must be a map');
    }
    final kind = stringAt(value, 'kind', where);
    if (kind != 'service' && kind != 'receiver') {
      throw ToolException(
        '$where: kind must be service or receiver, not "$kind"',
      );
    }
    if (value.containsKey('exported') && value['exported'] != false) {
      throw ToolException(
        '$where: exported: false is the only value accepted (SEC-08)',
      );
    }
    return AndroidComponent(
      kind: kind,
      className: stringAt(value, 'class', where),
      actions: [for (final a in listAt(value, 'actions', where)) a.toString()],
      fgsType: value['fgs_type']?.toString(),
    );
  }

  /// `service` or `receiver`.
  final String kind;
  final String className;

  /// Intent-filter actions; short names get `android.intent.action.`.
  final List<String> actions;

  /// `android:foregroundServiceType` of a service.
  final String? fgsType;
}

/// The keys of an app's `serenity.yaml` that sync v1 reads (PLATFORM §6).
class AppConfig {
  AppConfig._({
    required this.id,
    required this.androidPermissions,
    required this.iosPermissions,
    required this.capabilities,
    required this.foregroundServices,
    required this.exactAlarm,
    required this.components,
    required this.iosBackgroundModes,
    required this.audioBackground,
    required this.audioSpeech,
    required this.notifySystemChanges,
    required this.homewidget,
    required this.locales,
  });

  /// Reads `serenity.yaml` in [projectDir]. Keys that sync v1 doesn't handle
  /// yet fail when set to anything but their default, so an app never ships
  /// with a key silently ignored.
  factory AppConfig.read(String projectDir) {
    final path = join(projectDir, 'serenity.yaml');
    final y = readYamlMap(path);
    final permissions = mapAt(y, 'permissions', path);
    final android = mapAt(y, 'android', path);
    final ios = mapAt(y, 'ios', path);
    final audio = mapAt(y, 'audio', path);
    final notify = mapAt(y, 'notify', path);
    final homewidget = mapAt(y, 'homewidget', path);
    _unsupported(y, path);
    final services = [
      for (final s in listAt(android, 'foreground_services', path))
        s.toString(),
    ];
    for (final s in services) {
      if (!foregroundServiceTypes.containsKey(s)) {
        throw ToolException(
          '$path: android.foreground_services "$s" is not one of '
          '${foregroundServiceTypes.keys.join(', ')}',
        );
      }
    }
    final exactAlarm = android['exact_alarm']?.toString() ?? 'none';
    if (!const {'none', 'schedule', 'use'}.contains(exactAlarm)) {
      throw ToolException(
        '$path: android.exact_alarm must be none, schedule or use, not '
        '"$exactAlarm"',
      );
    }
    final components = listAt(android, 'components', path);
    final locales = [for (final l in listAt(y, 'locales', path)) l.toString()];
    for (final l in locales) {
      if (!localePattern.hasMatch(l)) {
        throw ToolException(
          '$path: locales "$l" is not a language code like en or pt-BR',
        );
      }
    }
    if (locales.toSet().length != locales.length) {
      throw ToolException('$path: locales lists a locale twice');
    }
    return AppConfig._(
      id: y['id']?.toString(),
      androidPermissions: [
        for (final p in listAt(permissions, 'android', path))
          _permission(p, '$path: permissions.android'),
      ],
      iosPermissions: [
        for (final p in listAt(permissions, 'ios', path)) p.toString(),
      ],
      capabilities: [
        for (final c in listAt(y, 'capabilities', path)) c.toString(),
      ],
      foregroundServices: services,
      exactAlarm: exactAlarm,
      components: [
        for (var i = 0; i < components.length; i++)
          AndroidComponent.parse(
            components[i],
            '$path: android.components[$i]',
          ),
      ],
      iosBackgroundModes: [
        for (final m in listAt(ios, 'background_modes', path)) m.toString(),
      ],
      audioBackground: audio['background'] == true,
      audioSpeech: audio['speech'] == true,
      notifySystemChanges: notify['system_changes'] == true,
      homewidget:
          listAt(homewidget, 'android', path).isNotEmpty ||
          listAt(homewidget, 'ios', path).isNotEmpty,
      locales: locales,
    );
  }

  /// `org.serenityapps.<app>`; null when absent.
  final String? id;
  final List<AndroidPermission> androidPermissions;

  /// iOS usage-string keys, e.g. `NSCameraUsageDescription`.
  final List<String> iosPermissions;
  final List<String> capabilities;
  final List<String> foregroundServices;

  /// `none`, `schedule` or `use`.
  final String exactAlarm;
  final List<AndroidComponent> components;
  final List<String> iosBackgroundModes;
  final bool audioBackground;
  final bool audioSpeech;
  final bool notifySystemChanges;

  /// Any `homewidget` entry, Android or iOS.
  final bool homewidget;

  /// Shipped locales, the first being the default (`en`); empty when absent.
  final List<String> locales;
}

/// `android.foreground_services` value → permission suffix.
const foregroundServiceTypes = {
  'mediaPlayback': 'MEDIA_PLAYBACK',
  'microphone': 'MICROPHONE',
  'health': 'HEALTH',
};

AndroidPermission _permission(Object? p, String where) {
  if (p is Map<String, Object?>) {
    final max = p['max_sdk'];
    final maxSdk = max == null ? null : int.tryParse(max.toString());
    if (max != null && maxSdk == null) {
      throw ToolException('$where: max_sdk "$max" is not a number');
    }
    return AndroidPermission(stringAt(p, 'name', where), maxSdk: maxSdk);
  }
  return AndroidPermission(p.toString());
}

/// Keys sync v2 (PLT-20) and the round-3b keys (PLT-14d) add; set, they fail.
void _unsupported(Map<String, Object?> y, String path) {
  final android = mapAt(y, 'android', path);
  final remove = mapAt(android, 'remove', path);
  final files = mapAt(y, 'files', path);
  final ios = mapAt(y, 'ios', path);
  final tests = mapAt(y, 'tests', path);
  final set = [
    if (listAt(android, 'tiles', path).isNotEmpty) 'android.tiles (PLT-20)',
    if (listAt(remove, 'permissions', path).isNotEmpty ||
        listAt(remove, 'components', path).isNotEmpty)
      'android.remove (PLT-14d)',
    if (listAt(files, 'incoming', path).isNotEmpty) 'files.incoming (PLT-20)',
    if (listAt(files, 'open_with', path).isNotEmpty) 'files.open_with (PLT-20)',
    if (listAt(mapAt(y, 'backup', path), 'exclude', path).isNotEmpty)
      'backup.exclude (PLT-20)',
    if (y['app_lock'] == true) 'app_lock (PLT-14d)',
    if (ios['app_group'] != null) 'ios.app_group',
    if (ios['time_sensitive'] == true) 'ios.time_sensitive',
    if (tests['android_unit'] == true) 'tests.android_unit (PLT-14d)',
  ];
  if (set.isNotEmpty) {
    throw ToolException(
      '$path: sync v1 does not handle ${set.join(', ')} yet; leave them at '
      'their defaults until that sync version lands',
    );
  }
}
