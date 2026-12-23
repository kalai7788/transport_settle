import 'dart:async';

/// Returns a single-subscription stream of distinct, immutable transport sets.
///
/// [none] represents no transport and is removed from mixed sets. Empty input
/// means no transport. A loss must last [grace] before being emitted, including
/// at startup. Repeated empty events cannot push that deadline back.
///
/// [readInitial] begins after subscribing. An event or error supersedes it.
/// Source errors cancel a pending loss and are forwarded. When the source
/// closes, pending losses finish their grace period. Cancelling drops them.
/// This reports interfaces only, not internet or server reachability.
Stream<Set<T>> settleTransports<T extends Object>(
  Stream<Iterable<T>> events, {
  required T none,
  Duration grace = const Duration(milliseconds: 800),
  Future<Iterable<T>> Function()? readInitial,
}) {
  if (grace.isNegative) {
    throw ArgumentError.value(grace, 'grace', 'Must be non-negative');
  }
  late StreamController<Set<T>> output;
  StreamSubscription<Iterable<T>>? upstream;
  Set<T>? previous;
  Timer? pending;
  var stopped = false;
  var ended = false;
  var observed = false;

  void emit(Set<T> value) {
    final last = previous;
    if (stopped ||
        (last != null &&
            last.length == value.length &&
            last.containsAll(value))) return;
    previous = value;
    output.add(value);
  }

  void clearTimer() {
    pending?.cancel();
    pending = null;
  }

  void fail(Object error, StackTrace trace) {
    if (stopped || ended) return;
    observed = true;
    clearTimer();
    output.addError(error, trace);
  }

  void accept(Iterable<T> items) {
    if (stopped || ended) return;
    observed = true;
    try {
      final active = Set<T>.unmodifiable(items.where((item) => item != none));
      if (active.isNotEmpty || grace == Duration.zero) {
        clearTimer();
        emit(active);
      } else if (previous?.isEmpty != true) {
        pending ??= Timer(grace, () {
          pending = null;
          emit(active);
          if (ended && !stopped) output.close();
        });
      }
    } catch (error, trace) {
      fail(error, trace);
    }
  }

  Future<void> seed() async {
    try {
      final initial = await readInitial!();
      if (!observed) accept(initial);
    } catch (error, trace) {
      if (!observed) fail(error, trace);
    }
  }

  output = StreamController<Set<T>>(
    onListen: () {
      upstream = events.listen(accept, onError: fail, onDone: () {
        ended = true;
        if (pending == null) output.close();
      });
      if (readInitial != null && !observed && !ended) unawaited(seed());
    },
    onCancel: () {
      stopped = true;
      clearTimer();
      if (!ended) return upstream!.cancel();
    },
  );
  return output.stream;
}
