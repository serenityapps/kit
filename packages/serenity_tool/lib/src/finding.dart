/// One broken rule.
class Finding {
  const Finding(this.rule, this.message);

  /// Short rule id, e.g. `lock-version`.
  final String rule;
  final String message;

  @override
  String toString() => '$rule: $message';
}
