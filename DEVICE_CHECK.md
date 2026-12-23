# Network handover check

Run this probe on a physical Android phone and iPhone. Record OS, device, package commit, plugin version and elapsed times for each run. These are expected outcomes, not recorded results.

Create a disposable Flutter project with `flutter create handover_probe`, enter that folder and follow the [installation steps](README.md#install-from-github) for both packages. Replace lib/main.dart with the following and run `flutter run` over USB.

~~~dart
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:transport_settle/transport_settle.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final plugin = Connectivity();
  final clock = Stopwatch()..start();
  void log(String label, Object value) =>
      debugPrint('${clock.elapsedMilliseconds} ms $label $value');
  Stream<Set<ConnectivityResult>> watch() => settleTransports<ConnectivityResult>(
    plugin.onConnectivityChanged.map((links) {
      log('raw', links);
      return links;
    }),
    none: ConnectivityResult.none,
    readInitial: () async {
      final links = await plugin.checkConnectivity();
      log('initial', links);
      return links;
    },
  ).map((links) {
    log('settled', links);
    return links;
  });
  var stream = watch();
  runApp(MaterialApp(home: Scaffold(body: Center(child: StatefulBuilder(
    builder: (context, update) => StreamBuilder<Set<ConnectivityResult>>(
      stream: stream,
      builder: (context, snapshot) => TextButton(
        onPressed: () => update(() { stream = watch(); }),
        child: Text('${snapshot.error ?? snapshot.data ?? "Waiting"} • Restart'),
      ),
    ),
  )))));
}
~~~

1. Start on Wi-Fi. Check the first settled set against the latest raw interfaces.
2. Switch to cellular data. If the raw gap is shorter than 800 ms, expect no empty set. If no gap occurs, record that case as untested.
3. Disable Wi-Fi and cellular data for five seconds. Expect one empty set about 800 ms after the first continuous loss. Reconnect and expect immediate recovery.
4. Background the app, change the active connection, resume and tap Restart. Verify the new initial read and check for duplicate listeners. Restart starts a new sequence, so its first value can repeat.

Use the console timestamps to distinguish delayed OS notifications from filtering. Interface availability alone cannot establish internet access.
