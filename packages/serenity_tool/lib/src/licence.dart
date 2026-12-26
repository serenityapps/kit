import 'dart:io';

import 'files.dart';

/// Result of reading a package's licence file offline.
class LicenceVerdict {
  const LicenceVerdict(this.allowed, this.name);

  final bool allowed;

  /// What was recognised: `MIT`, `GPL family`, `no licence file`, …
  final String name;
}

const _files = [
  'LICENSE',
  'LICENSE.md',
  'LICENSE.txt',
  'LICENCE',
  'LICENCE.md',
  'COPYING',
];

/// Text markers of the licences ENGINEERING §13.3 forbids. Checked first: a
/// file that also grants an allowed licence still needs a human.
const _forbidden = {
  'general public license': 'GPL family',
  'affero': 'GPL family',
  'server side public license': 'SSPL',
  'non-commercial': 'non-commercial',
  'noncommercial': 'non-commercial',
};

/// Text markers of the licences ENGINEERING §13.3 allows.
const _allowed = {
  'apache license': 'Apache-2.0',
  'permission is hereby granted, free of charge': 'MIT',
  'redistribution and use in source and binary forms': 'BSD',
  'permission to use, copy, modify, and/or distribute this software': 'ISC',
  'permission to use, copy, modify, and distribute this software': 'ISC',
  'altered source versions must be plainly marked': 'Zlib',
  'free and unencumbered software released into the public domain': 'Unlicense',
  'cc0 1.0 universal': 'CC0',
};

/// Classifies the licence file in the package at [dir] by its text. Offline
/// and conservative: anything unrecognised is not allowed ("unknown" is
/// forbidden by ENGINEERING §13.3).
LicenceVerdict classifyLicence(String dir) {
  for (final name in _files) {
    final file = File(join(dir, name));
    if (!file.existsSync()) continue;
    final text = file.readAsStringSync().toLowerCase().replaceAll(
      RegExp(r'\s+'),
      ' ',
    );
    for (final e in _forbidden.entries) {
      if (text.contains(e.key)) return LicenceVerdict(false, e.value);
    }
    for (final e in _allowed.entries) {
      if (text.contains(e.key)) return LicenceVerdict(true, e.value);
    }
    return const LicenceVerdict(false, 'unknown licence');
  }
  return const LicenceVerdict(false, 'no licence file');
}
