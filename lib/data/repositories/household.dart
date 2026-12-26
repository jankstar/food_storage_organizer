import '../../network/discovery/peer.dart';
import '../../network/signaling/membership.dart';
import '../../network/signaling/signed_text.dart';

/// What this device knows about its own place in the household.
class StoredHousehold {
  const StoredHousehold({
    required this.id,
    required this.founder,
    required this.chain,
  });

  final String id;
  final Founder founder;
  final List<SignedText> chain;
}

/// A device in the list of the household.
class HouseholdDevice {
  const HouseholdDevice({
    required this.id,
    required this.memberId,
    required this.name,
    required this.platform,
    required this.isOwn,
  });

  final String id;

  /// Null, like [name] and [platform], until the synchronization brings them
  /// (S-06).
  final String? memberId;
  final String? name;
  final PeerPlatform? platform;
  final bool isOwn;
}

class HouseholdMember {
  const HouseholdMember({
    required this.id,
    required this.name,
    required this.color,
    required this.devices,
  });

  final String id;
  final String name;

  /// Code of a `MemberColor`, maybe of a newer version.
  final String color;
  final List<HouseholdDevice> devices;

  bool get isOwn => devices.any((device) => device.isOwn);
}

/// What the household page shows.
class HouseholdOverview {
  const HouseholdOverview({
    required this.hasHousehold,
    required this.needsReadmission,
    required this.members,
    required this.unassigned,
  });

  final bool hasHousehold;

  /// Whether this device got a new id and has to be admitted again (A-23).
  final bool needsReadmission;
  final List<HouseholdMember> members;

  /// Devices without a known member.
  final List<HouseholdDevice> unassigned;

  HouseholdMember? get ownMember =>
      members.where((member) => member.isOwn).firstOrNull;
}

/// Data this device brings into a household.
typedef OwnData = ({int products, int entries});
