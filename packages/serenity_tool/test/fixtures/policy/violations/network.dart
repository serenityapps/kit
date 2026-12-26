// Network APIs (SEC-09).
import 'dart:io' as io;

import 'package:http/http.dart' as http;

/// Opens a socket.
Future<void> fetch() async {
  final client = io.HttpClient();
  await io.Socket.connect('example.org', 80);
  await http.get(Uri.parse('https://example.org'));
  client.close();
}
