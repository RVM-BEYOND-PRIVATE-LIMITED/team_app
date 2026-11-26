import 'package:core_network/core_network.dart';

/// One unsent mark in a one-on-one or a 100-question skill test (team_app
/// #162, #164). The [key] is made once, with the change: a retry of the same
/// change sends the same key, so the server never applies it twice.
class CrmEvalChange {
  CrmEvalChange({
    required this.qNo,
    this.score,
    this.skipped = false,
    this.remark,
    this.reason,
    String? key,
  }) : key = key ?? IdempotencyInterceptor.newKey();

  final int qNo;
  final double? score;
  final bool skipped;
  final String? remark;
  final String? reason;
  final String key;

  bool sameMark(Object other) =>
      other is CrmEvalChange &&
      other.qNo == qNo &&
      other.score == score &&
      other.skipped == skipped &&
      other.remark == remark;
}

/// The marking change queue the two testing screens share (team_app #162,
/// #164): one key per change, kept when a change is retried; unsent changes
/// stay in order, and a network drop stops the send until the next action or
/// a manual Retry calls [flush] again. The server's copy is the truth when a
/// screen is reopened; this queue only covers the changes made on it.
class CrmEvalQueue {
  CrmEvalQueue(this._send);

  final Future<void> Function(CrmEvalChange change) _send;
  final List<CrmEvalChange> _pending = [];
  bool _sending = false;
  Failure? _lastFailure;

  List<CrmEvalChange> get pending => List.unmodifiable(_pending);
  bool get hasPending => _pending.isNotEmpty;
  Failure? get lastFailure => _lastFailure;

  /// Adds [change] to the end (unless the same mark is already waiting) and
  /// sends what is waiting, in order.
  Future<void> enqueue(CrmEvalChange change) async {
    if (!_pending.any((waiting) => waiting.sameMark(change))) {
      _pending.add(change);
    }
    await flush();
  }

  /// A manual Retry: the same changes, the same keys.
  Future<void> retry() => flush();

  Future<void> flush() async {
    if (_sending) return;
    _sending = true;
    _lastFailure = null;
    try {
      while (_pending.isNotEmpty) {
        final change = _pending.first;
        try {
          await _send(change);
          _pending.removeAt(0);
        } on Failure catch (failure) {
          _lastFailure = failure;
          break;
        } catch (_) {
          _lastFailure = const UnknownFailure();
          break;
        }
      }
    } finally {
      _sending = false;
    }
  }

  void clear() => _pending.clear();
}
