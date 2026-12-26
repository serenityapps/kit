// policy.yaml banned_entry_points.
// ignore_for_file: undefined_identifier

/// Calls the banned names: bare, on an instance and qualified.
Future<void> open(dynamic doc, dynamic player) async {
  await PdfDocument.openUri(Uri.parse('https://example.org/a.pdf'));
  await doc.openUri('x');
  Pdfrx.createHttpClient = () => null;
  await player.loadUrl('https://example.org/a.mp3');
  final ok = Pdfrx.version;
}
