import 'service_txt.dart';

/// Service type of the app (S-10).
const String serviceType = '_food-storage._tcp';

/// Event reported by a [DiscoveryService].
sealed class DiscoveryEvent {
  const DiscoveryEvent();
}

/// The search is running.
class SearchStarted extends DiscoveryEvent {
  const SearchStarted();
}

/// The search ended with an error and reports nothing more.
class SearchFailed extends DiscoveryEvent {
  const SearchFailed(this.message);

  final String message;
}

/// A service appeared, changed or was resolved.
class ServiceSeen extends DiscoveryEvent {
  const ServiceSeen({
    required this.name,
    required this.attributes,
    this.addresses = const [],
    this.port = 0,
  });

  final String name;
  final Map<String, String> attributes;

  /// Empty until the service is resolved.
  final List<String> addresses;

  /// 0 until the service is resolved.
  final int port;
}

/// A service disappeared. Attributes are not guaranteed, only the name is.
class ServiceLost extends DiscoveryEvent {
  const ServiceLost(this.name);

  final String name;
}

/// Information for the event log only.
class DiscoveryNotice extends DiscoveryEvent {
  const DiscoveryNotice(this.message);

  final String message;
}

/// Announces this device and searches for others.
abstract interface class DiscoveryService {
  /// Starts announcing [own] on [port] and searching for services. Without
  /// [own], it only searches (S-49).
  Future<void> start({
    required ServiceTxt? own,
    required int port,
    required void Function(DiscoveryEvent event) onEvent,
  });

  /// Determines addresses and port of a visible service again. The answer
  /// arrives as [ServiceSeen]. Does nothing if the service is not visible.
  Future<void> resolveAgain(String serviceName);

  /// Stops both. Safe to call when not started or only partly started.
  Future<void> stop();
}
