import 'dart:async';
import 'package:transport_settle/transport_settle.dart';

Future<void> main() async {
  final events = StreamController<List<String>>();
  final done = settleTransports<String>(events.stream,
          none: 'none', grace: const Duration(milliseconds: 100))
      .forEach(
          (links) => print(links.isEmpty ? 'No transport' : links.join(', ')));
  events.add(['wifi']);
  events.add(['none']);
  await Future<void>.delayed(const Duration(milliseconds: 20));
  events.add(['wifi']);
  events.add(['mobile']);
  events.add(['none']);
  await events.close();
  await done;
}
