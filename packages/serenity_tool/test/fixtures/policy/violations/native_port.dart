// Copied to lib/src/native/: too long and with branches.
// ignore_for_file: public_member_api_docs

class BigPort {
  BigPort(this.call);

  final Future<Object?> Function(String) call;

  Future<Object?> one(bool loud) {
    if (loud) {
      return call('loud');
    }
    final String? maybe = loud ? 'a' : null;
    final picked = maybe ?? 'b';
    final length = maybe?.length;
    return call('$picked$length');
  }

  Future<Object?> two() => call('two');
  Future<Object?> three() => call('three');
  Future<Object?> four() => call('four');
  Future<Object?> five() => call('five');
  Future<Object?> six() => call('six');
  Future<Object?> seven() => call('seven');
  Future<Object?> eight() => call('eight');
  Future<Object?> nine() => call('nine');
}
