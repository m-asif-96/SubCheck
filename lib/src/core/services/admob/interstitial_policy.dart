/// Frequency cap that keeps full-screen ads occasional.
class InterstitialPolicy {
  InterstitialPolicy({
    this.actionsPerAd = 3,
    this.minInterval = const Duration(minutes: 3),
  });

  final int actionsPerAd;
  final Duration minInterval;

  int _actions = 0;
  DateTime? _lastShown;

  void recordAction() => _actions++;

  bool isDue(DateTime now) {
    if (_actions < actionsPerAd) return false;
    final last = _lastShown;
    return last == null || now.difference(last) >= minInterval;
  }

  void recordShown(DateTime now) {
    _actions = 0;
    _lastShown = now;
  }
}
