import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_storage_organizer/network/discovery/bonsoir_discovery_service.dart';
import 'package:food_storage_organizer/network/discovery/discovery_service.dart';

import '../../support/fakes.dart';

/// Simulates the native side of bonsoir through its platform channels.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  const channelName = 'fr.skyost.bonsoir';
  const channel = MethodChannel(channelName);

  late List<MethodCall> calls;
  late Map<String, MockStreamHandlerEventSink> sinks;
  late List<DiscoveryEvent> events;
  late BonsoirDiscoveryService service;

  setUp(() {
    calls = [];
    sinks = {};
    events = [];
    service = BonsoirDiscoveryService(retryDelay: Duration.zero);
    final messenger = binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      final [action, method] = call.method.split('.');
      if (method == 'initialize') {
        final id = (call.arguments as Map)['id'];
        messenger.setMockStreamHandler(
          EventChannel('$channelName.$action.$id'),
          MockStreamHandler.inline(
            onListen: (_, sink) {
              sinks[action] = sink;
            },
          ),
        );
      }
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  });

  Map<String, Object?> native(String id, {bool resolved = false}) => {
    'id': id,
    'service': {
      'service.name': txt().serviceName,
      'service.type': serviceType,
      'service.port': resolved ? 50123 : 0,
      'service.hostAddresses': [if (resolved) '192.168.1.20'],
      'service.hostname': resolved ? 'phone.local.' : null,
      'service.attributes': txt().toAttributes(),
    },
  };

  Future<void> start() =>
      service.start(own: ownTxt, port: 50000, onEvent: events.add);

  int count(String method) => calls.where((c) => c.method == method).length;

  test('announces, searches, resolves and stops', () async {
    await start();
    final broadcast =
        calls.singleWhere((c) => c.method == 'broadcast.start').arguments
            as Map;
    expect(broadcast['service.name'], 'fso-11111111');
    expect(broadcast['service.type'], '_food-storage._tcp');
    expect(broadcast['service.port'], 50000);
    expect(broadcast['service.attributes'], ownTxt.toAttributes());

    final sink = sinks['discovery']!;
    sink.success({'id': 'discoveryStarted'});
    sink.success(native('discoveryServiceFound'));
    await pumpEventQueue();
    expect(count('discovery.resolveService'), 1);
    sink.success(native('discoveryServiceResolved', resolved: true));
    sink.success(native('discoveryServiceLost', resolved: true));
    // Late answer for a service that is already gone.
    sink.success(native('discoveryServiceResolved', resolved: true));
    await pumpEventQueue();

    expect(events, hasLength(4));
    expect(events[0], isA<SearchStarted>());
    expect((events[1] as ServiceSeen).addresses, isEmpty);
    expect((events[2] as ServiceSeen).addresses, ['192.168.1.20']);
    expect((events[2] as ServiceSeen).port, 50123);
    expect((events[3] as ServiceLost).name, txt().serviceName);

    await service.stop();
    await service.stop();
    expect(count('discovery.stop'), 1);
    expect(count('broadcast.stop'), 1);
  });

  test('retries a failed resolution a limited number of times', () async {
    await start();
    final sink = sinks['discovery']!;
    sink.success(native('discoveryServiceFound'));
    await pumpEventQueue();
    for (var i = 0; i < 10; i++) {
      sink.success(native('discoveryServiceResolveFailed'));
      await pumpEventQueue();
    }
    expect(count('discovery.resolveService'), 5);
    await service.stop();
  });

  test('resolves a visible service again on demand', () async {
    await start();
    final sink = sinks['discovery']!;
    final name = txt().serviceName;
    await service.resolveAgain(name);
    expect(count('discovery.resolveService'), 0);

    sink.success(native('discoveryServiceFound'));
    sink.success(native('discoveryServiceResolved', resolved: true));
    await pumpEventQueue();
    await service.resolveAgain(name);
    expect(count('discovery.resolveService'), 2);
    sink.success(native('discoveryServiceResolved', resolved: true));
    await pumpEventQueue();
    expect(events.whereType<ServiceSeen>(), hasLength(3));

    sink.success(native('discoveryServiceLost'));
    await pumpEventQueue();
    await service.resolveAgain(name);
    expect(count('discovery.resolveService'), 2);
    await service.stop();
  });

  test('only a failed browser ends the search', () async {
    await start();
    final sink = sinks['discovery']!;
    sink.error(code: 'discoveryError', message: 'not resolved');
    await pumpEventQueue();
    expect(events.single, isA<DiscoveryNotice>());
    sink.error(code: 'discoveryError', message: 'failed', details: -65570);
    await pumpEventQueue();
    expect((events.last as SearchFailed).message, 'failed');
    await service.stop();
  });
}
