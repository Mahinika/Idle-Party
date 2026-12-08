import 'game_logic.dart';

/// How an ephemeral notice should look. One slot — never toast + clear at once.
enum NoticeKind {
  /// Buys, claims, tips, softups.
  tip,

  /// Floor / KEY / zone payoff.
  celebrate,

  /// Wipe / hard stop (replaces anything).
  danger,
}

/// Single ephemeral notice + Welcome Back lifetime — not combat state.
class UiFeedback {
  String? _message;
  double _life = 0;
  NoticeKind _kind = NoticeKind.tip;
  String? _lastMessage;
  DateTime? _lastAt;

  /// One tip waiting while [celebrate] owns the slot.
  String? _pendingTip;
  double _pendingTipLife = 0;
  NoticeKind _pendingKind = NoticeKind.tip;

  /// Text of the current first-power banner, if one is up.
  String? _powerMessage;

  OfflineProgressResult? _offlineSummary;
  double _offlineSummaryLife = 0;
  int _offlineWelcomePinned = 0;

  /// Last floor payoff. A new clear replaces it so lines do not stack
  /// on the party.
  static const int lootLogCap = 1;
  final List<String> _lootLog = <String>[];

  /// Active notice text (any kind).
  String? get toast => _life > 0 ? _message : null;

  NoticeKind get noticeKind => _kind;

  bool get celebrating => toast != null && _kind == NoticeKind.celebrate;

  /// True while the celebrate slot shows a [presentPower] banner. The toast
  /// pops in for it instead of just appearing.
  bool get powerMoment =>
      celebrating && _powerMessage != null && _message == _powerMessage;

  /// Back-compat for HUD that keyed off the old clear banner.
  String? get clearSummary => celebrating ? _message : null;

  OfflineProgressResult? get offlineSummary =>
      _offlineSummaryLife > 0 ? _offlineSummary : null;

  /// Floor gold / XP / essence lines. Newest last. Not the green toast.
  List<String> get lootLog => List<String>.unmodifiable(_lootLog);

  /// Adds one floor payoff. Drops the oldest past [lootLogCap].
  /// Same line twice in a row is one entry (clear can fire twice).
  bool pushLootLine(String line) {
    final text = line.trim();
    if (text.isEmpty) return false;
    if (_lootLog.isNotEmpty && _lootLog.last == text) return false;
    _lootLog.add(text);
    if (_lootLog.length > lootLogCap) {
      _lootLog.removeRange(0, _lootLog.length - lootLogCap);
    }
    return true;
  }

  void clearLootLog() => _lootLog.clear();

  /// Floor CLEAR lines (`F4 CLEAR · +54g · +243 XP`, Spire clears).
  static bool isFloorClearLine(String line) {
    return RegExp(r'\bF\d+ CLEAR\b').hasMatch(line) ||
        line.startsWith('Spire F');
  }

  /// Drop floor-clear payoffs so they cannot sit on the wipe panel or the
  /// coach row after the panel closes. Other loot lines stay.
  bool dropFloorClearLines() {
    final before = _lootLog.length;
    _lootLog.removeWhere(isFloorClearLine);
    return _lootLog.length != before;
  }

  bool get hasActiveTimers =>
      _life > 0 || _pendingTip != null || _offlineSummaryLife > 0;

  bool get toastWasShowing => _message != null || _life > 0;

  /// Tip / danger notice. [presentClear] is celebrate.
  /// Returns false when identical-spam is dropped.
  bool showToast(
    String message, {
    double life = 2.4,
    NoticeKind kind = NoticeKind.tip,
    bool replace = false,
  }) {
    // A1: the first-power banner keeps the slot for its whole life. A
    // floor clear in the same beat waits behind it; danger still wins.
    if (kind == NoticeKind.celebrate && powerMoment) {
      if (message == _message) return false;
      _pendingTip = message;
      _pendingTipLife = life;
      _pendingKind = NoticeKind.celebrate;
      return true;
    }
    if (kind == NoticeKind.celebrate) {
      return _setNotice(message, life: life, kind: kind);
    }
    if (kind == NoticeKind.danger) {
      _pendingTip = null;
      _pendingKind = NoticeKind.tip;
      return _setNotice(message, life: life, kind: kind);
    }
    // Tip while celebrate owns the slot → queue one tip for after.
    if (celebrating) {
      if (powerMoment && _pendingKind == NoticeKind.celebrate) {
        // A floor clear already waits behind the banner; keep it.
        return true;
      }
      _pendingTip = message;
      _pendingTipLife = life;
      _pendingKind = NoticeKind.tip;
      _lastMessage = message;
      _lastAt = DateTime.now();
      return true;
    }
    return _setTip(message, life: life, replace: replace);
  }

  /// Floor / KEY / zone celebration — same slot as toast, green style.
  bool presentClear(String text, {double life = 2.8}) =>
      showToast(text, life: life, kind: NoticeKind.celebrate);

  /// First-power banner: the celebrate slot, drawn with a pop-in.
  bool presentPower(String text, {double life = 4.0}) {
    final shown = showToast(text, life: life, kind: NoticeKind.celebrate);
    if (shown) _powerMessage = text;
    return shown;
  }

  void clearToast() {
    if (_message == null && _life <= 0 && _pendingTip == null) return;
    _message = null;
    _life = 0;
    _pendingTip = null;
    _pendingKind = NoticeKind.tip;
    _powerMessage = null;
    _kind = NoticeKind.tip;
  }

  void dismissOfflineSummary() {
    _offlineSummary = null;
    _offlineSummaryLife = 0;
    _offlineWelcomePinned = 0;
  }

  void presentOffline(OfflineProgressResult summary, {double life = 14}) {
    _offlineSummary = summary;
    _offlineSummaryLife = life;
  }

  /// Holds the Welcome Back summary until [releaseOfflineWelcomeSummary].
  void pinOfflineWelcomeSummary() {
    _offlineWelcomePinned++;
  }

  void releaseOfflineWelcomeSummary() {
    if (_offlineWelcomePinned <= 0) return;
    _offlineWelcomePinned--;
  }

  void tick(double dt) {
    if (_life > 0) {
      _life = (_life - dt).clamp(0, 99);
      if (_life <= 0) {
        _message = null;
        if (_pendingTip != null) {
          final tip = _pendingTip!;
          final tipLife = _pendingTipLife;
          _pendingTip = null;
          _message = tip;
          _life = tipLife;
          _kind = _pendingKind;
          _pendingKind = NoticeKind.tip;
        } else {
          _kind = NoticeKind.tip;
        }
      }
    }
    if (_offlineSummaryLife > 0 && _offlineWelcomePinned <= 0) {
      _offlineSummaryLife = (_offlineSummaryLife - dt).clamp(0, 99);
      if (_offlineSummaryLife <= 0) _offlineSummary = null;
    }
  }

  bool _setNotice(
    String message, {
    required double life,
    required NoticeKind kind,
  }) {
    final now = DateTime.now();
    // Celebrate (CLEAR) needs a longer window — floor clear can fire twice
    // in the same beat from stairs + room-complete.
    final windowMs = kind == NoticeKind.celebrate ? 3500 : 1500;
    if (_lastMessage == message &&
        _lastAt != null &&
        now.difference(_lastAt!).inMilliseconds < windowMs) {
      return false;
    }
    _lastMessage = message;
    _lastAt = now;
    _message = message;
    _life = life;
    _kind = kind;
    if (kind == NoticeKind.celebrate) {
      // Fresh celebrate drops a queued tip that belonged to the prior beat.
      _pendingTip = null;
      _pendingKind = NoticeKind.tip;
    }
    return true;
  }

  bool _setTip(String message, {required double life, bool replace = false}) {
    final now = DateTime.now();
    if (_lastMessage == message &&
        _lastAt != null &&
        now.difference(_lastAt!).inMilliseconds < 1500) {
      return false;
    }
    _lastMessage = message;
    _lastAt = now;
    if (!replace &&
        _message != null &&
        _life > 0.35 &&
        _kind == NoticeKind.tip &&
        _message != message &&
        (_message!.length + message.length) < 72 &&
        !_isCleanupToast(_message!) &&
        !_isCleanupToast(message)) {
      _message = '$_message · $message';
    } else {
      _message = message;
    }
    _life = life;
    _kind = NoticeKind.tip;
    return true;
  }

  static bool _isCleanupToast(String m) {
    final lower = m.toLowerCase();
    return lower.contains('junk') ||
        lower.contains('scrap') ||
        lower.contains('disassemble') ||
        lower.contains('cleaned') ||
        lower.contains('sold ') ||
        lower.contains('ilvl') ||
        lower.contains('bag unstuck') ||
        lower.contains('bag full') ||
        lower.contains('bag cleared');
  }
}
