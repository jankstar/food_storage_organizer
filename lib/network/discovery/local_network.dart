import 'dart:io';

/// Whether this device has an address in some local network.
typedef HasLocalNetwork = Future<bool> Function();

/// Asks the system for its network interfaces.
///
/// The search alone cannot tell: without any network, macOS still reports the
/// service of the device itself.
Future<bool> hasLocalNetwork() async {
  final interfaces = await NetworkInterface.list(includeLinkLocal: true);
  return interfaces.any(
    (interface) => isLocalNetwork(interface.name, interface.addresses),
  );
}

/// Mobile data and VPN do not lead to the other devices.
const _otherNetworks = ['pdp_ip', 'utun', 'ipsec', 'ppp'];

/// Link-local IPv6 addresses do not count, because interfaces have them even
/// without a connection. Link-local IPv4 addresses do: two devices connected by
/// cable use them.
bool isLocalNetwork(String name, List<InternetAddress> addresses) =>
    !_otherNetworks.any(name.startsWith) &&
    addresses.any(
      (address) =>
          !address.isLoopback &&
          (address.type == InternetAddressType.IPv4 || !address.isLinkLocal),
    );
