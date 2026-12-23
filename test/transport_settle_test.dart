import 'dart:async';
import 'package:fake_async/fake_async.dart';
import 'package:test/test.dart';
import 'package:transport_settle/transport_settle.dart';

const ms = Duration(milliseconds: 1);
void main() {
  void scenario(
      String name,
      void Function(FakeAsync, StreamController<List<String>>, List<Object>,
              StreamSubscription<Set<String>>, Completer<List<String>>)
          run) {
    test(
        name,
        () => fakeAsync((clock) {
              final input = StreamController<List<String>>(sync: true);
              final seen = <Object>[];
              final seed = Completer<List<String>>();
              final sub = settleTransports<String>(input.stream,
                      none: 'none',
                      grace: ms * 100,
                      readInitial: () => seed.future)
                  .listen(seen.add,
                      onError: seen.add, onDone: () => seen.add('done'));
              run(clock, input, seen, sub, seed);
              sub.cancel();
              clock.flushMicrotasks();
              expect(clock.nonPeriodicTimerCount, 0);
            }));
  }

  scenario('iOS handover suppresses a transient loss', (t, s, out, sub, seed) {
    s.add(['wifi']);
    s.add(['none']);
    t.elapse(ms * 99);
    s.add(['wifi']);
    t.elapse(ms * 200);
    expect(out, [
      {'wifi'}
    ]);
  });
  scenario('repeated losses cannot postpone a real warning',
      (t, s, out, sub, seed) {
    s.add(['wifi']);
    s.add([]);
    t.elapse(ms * 80);
    s.add(['none']);
    t.elapse(ms * 19);
    expect(out.length, 1);
    t.elapse(ms);
    expect(out, [
      {'wifi'},
      <String>{}
    ]);
    s.add(['mobile']);
    t.flushMicrotasks();
    expect(out.last, {'mobile'});
  });
  scenario('mixed, repeated and reordered values', (t, s, out, sub, seed) {
    s.add(['wifi', 'none', 'mobile', 'wifi']);
    s.add(['mobile', 'wifi']);
    t.flushMicrotasks();
    expect(out, [
      {'wifi', 'mobile'}
    ]);
    expect(() => (out.single as Set<String>).clear(), throwsUnsupportedError);
  });
  scenario('ignore late initial read', (t, s, out, sub, seed) {
    s.add(['mobile']);
    seed.complete(['wifi']);
    t.flushMicrotasks();
    expect(out, [
      {'mobile'}
    ]);
  });
  scenario('initial read before any event', (t, s, out, sub, seed) {
    seed.complete(['wifi']);
    t.flushMicrotasks();
    expect(out, [
      {'wifi'}
    ]);
  });
  scenario('cancellation clears timer and listener', (t, s, out, sub, seed) {
    s.add([]);
    sub.cancel();
    t.elapse(ms * 101);
    expect(out, isEmpty);
    expect(s.hasListener, isFalse);
  });
  scenario('errors cancel pending warning', (t, s, out, sub, seed) {
    s.add([]);
    s.addError('error');
    t.elapse(ms * 200);
    expect(out, ['error']);
  });
  scenario('close waits for pending loss', (t, s, out, sub, seed) {
    s.add([]);
    s.close();
    t.elapse(ms * 100);
    expect(out, [<String>{}, 'done']);
  });
  test('negative grace rejected', () {
    expect(
        () => settleTransports<String>(const Stream.empty(),
            none: 'none', grace: ms * (-1)),
        throwsArgumentError);
  });
}
