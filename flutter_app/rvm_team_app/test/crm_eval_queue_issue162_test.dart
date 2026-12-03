import 'package:core_network/core_network.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rvm_team_app/features/crm/crm_eval_queue.dart';

/// The change queue shared by the one-on-one (#162) and skill-test (#164)
/// marking screens: one key per change, order kept, a retry sends the same
/// key.
void main() {
  test('keeps the unsent changes in order', () async {
    final sent = <int>[];
    final queue = CrmEvalQueue((change) async {
      sent.add(change.qNo);
    });

    await queue.enqueue(CrmEvalChange(qNo: 3, score: 1));
    await queue.enqueue(CrmEvalChange(qNo: 1, score: 0.5));
    await queue.enqueue(CrmEvalChange(qNo: 2, skipped: true));

    expect(sent, [3, 1, 2]);
    expect(queue.hasPending, isFalse);
  });

  test('a retry of the same change reuses its key', () async {
    final keys = <String>[];
    final change = CrmEvalChange(qNo: 4, score: 1);
    var fails = true;
    final queue = CrmEvalQueue((sent) async {
      keys.add(sent.key);
      if (fails) {
        fails = false;
        throw const NoConnectionFailure();
      }
    });

    await queue.enqueue(change);
    expect(queue.hasPending, isTrue);
    expect(queue.lastFailure, isA<NoConnectionFailure>());

    await queue.retry();
    expect(queue.hasPending, isFalse);
    expect(keys, hasLength(2));
    expect(keys.first, keys.last);
    expect(keys.first, change.key);
  });

  test('a network drop stops the send until the next Retry', () async {
    final sent = <int>[];
    var offline = true;
    final queue = CrmEvalQueue((change) async {
      if (offline && change.qNo == 2) throw const NoConnectionFailure();
      sent.add(change.qNo);
    });

    await queue.enqueue(CrmEvalChange(qNo: 2, score: 1));
    await queue.enqueue(CrmEvalChange(qNo: 5, score: 0.5));
    expect(sent, isEmpty);
    expect(queue.pending.map((change) => change.qNo), [2, 5]);
    expect(queue.lastFailure, isA<NoConnectionFailure>());

    offline = false;
    await queue.retry();
    expect(sent, [2, 5]);
    expect(queue.hasPending, isFalse);
  });

  test('the same mark is not queued twice while it is waiting', () async {
    var offline = true;
    final queue = CrmEvalQueue((change) async {
      if (offline) throw const NoConnectionFailure();
    });

    await queue.enqueue(CrmEvalChange(qNo: 1, score: 1));
    await queue.enqueue(CrmEvalChange(qNo: 1, score: 1));

    expect(queue.pending.map((change) => change.qNo), [1]);
    offline = false;
    await queue.retry();
    expect(queue.hasPending, isFalse);
  });
}
