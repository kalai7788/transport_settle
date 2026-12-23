# transport_settle

Keep a Flutter app's offline banner from flashing during a brief network handover. A change from Wi-Fi to no interface and back to Wi-Fi within the grace period produces just one Wi-Fi state. A sustained loss produces an empty set.

This independent Dart package was motivated by [connectivity_plus issue 3453](https://github.com/fluttercommunity/plus_plugins/issues/3453). It filters interface events in your app. A reported Wi-Fi connection does not guarantee that a server is reachable.

## Install from GitHub

Add this entry under dependencies in your app's pubspec.yaml. The example also uses [connectivity_plus](https://pub.dev/packages/connectivity_plus), which you can add with `flutter pub add connectivity_plus`.

~~~yaml
dependencies:
  transport_settle:
    git:
      url: https://github.com/kalai7788/transport_settle.git
      ref: main
~~~

Run `flutter pub get`. Create the stream once per screen or service, outside the build method.

~~~dart
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:transport_settle/transport_settle.dart';

Stream<Set<ConnectivityResult>> watchLinks() {
  final plugin = Connectivity();
  return settleTransports<ConnectivityResult>(
    plugin.onConnectivityChanged,
    none: ConnectivityResult.none,
    readInitial: plugin.checkConnectivity,
    grace: const Duration(milliseconds: 800),
  );
}
~~~

Use a StreamBuilder or cancel the subscription on disposal. Show an unknown state until the first event. On Android, recheck current interfaces when returning to the foreground, for example by recreating the watch and cancelling the old one.

## Behavior

| Input | Output |
| --- | --- |
| Wi-Fi returns after 200 ms | No loss event with the default 800 ms grace period |
| Repeated reports of no interfaces | One empty set when the original deadline expires |
| Mobile data replaces Wi-Fi | New set immediately |
| Same interfaces in another order | No duplicate event |
| Initial read finishes after a live event | Live event wins |

The output accepts one subscription. Pausing buffers output while source time continues. Errors cancel pending warnings and reach the listener. Closing the source lets pending losses finish their grace period. Cancelling the subscription drops pending losses.

## Run the example and tests

~~~sh
dart pub get
dart analyze
dart test
dart run example/main.dart
~~~

The example uses simulated events and prints wifi, mobile and No transport in order. Before deploying, test Wi-Fi handovers, airplane mode and app resume on your supported devices.

MIT license · No runtime dependencies
