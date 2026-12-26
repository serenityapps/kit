// A thin port: one call, no branches. Nullable types are not branches.
// ignore_for_file: public_member_api_docs

typedef Invoke = Future<Object?> Function(String method, [Object? args]);

class HapticsPort {
  HapticsPort(this._invoke);

  final Invoke _invoke;
  String? lastMethod;

  Future<Object?> vibrate(int ms) {
    final String? method = 'vibrate';
    lastMethod = method;
    return _invoke('vibrate', <String, Object?>{'ms': ms});
  }
}
