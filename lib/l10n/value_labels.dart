import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import '../network/discovery/discovery_controller.dart';
import '../network/signaling/connect_policy.dart';
import '../network/signaling/handshake_result.dart';
import '../network/transport/sync_transport.dart';
import '../network/transport/test_messages.dart';
import 'app_localizations.dart';

// Translates values of the network code for the user interface. The event log
// has its own texts.

extension ConnectModeLabel on ConnectMode {
  String label(AppLocalizations l10n) => switch (this) {
    ConnectMode.automatic => l10n.connectModeAutomatic,
    ConnectMode.button => l10n.connectModeButton,
  };
}

extension SearchStateLabel on SearchState {
  String label(AppLocalizations l10n) => switch (this) {
    SearchState.stopped => l10n.searchStopped,
    SearchState.starting => l10n.searchStarting,
    SearchState.running => l10n.searchRunning,
    SearchState.failed => l10n.searchFailed,
  };
}

extension RejectReasonLabel on RejectReason {
  String label(AppLocalizations l10n) => switch (this) {
    RejectReason.certificate => l10n.rejectedCertificate,
    RejectReason.signature => l10n.rejectedSignature,
    RejectReason.deviceId => l10n.rejectedDeviceId,
    RejectReason.byPeer => l10n.rejectedByPeer,
  };
}

extension DisconnectReasonLabel on DisconnectReason {
  String label(AppLocalizations l10n) => switch (this) {
    DisconnectReason.user => l10n.disconnectedByUser,
    DisconnectReason.peer => l10n.disconnectedByPeer,
    DisconnectReason.paused => l10n.disconnectedPaused,
    DisconnectReason.silence => l10n.disconnectedSilence,
    DisconnectReason.lost => l10n.disconnectedLost,
    DisconnectReason.setup => l10n.disconnectedSetup,
  };
}

extension TestResultLabel on TestResult {
  String label(AppLocalizations l10n) => switch (this) {
    TestResult.pending => l10n.testPending,
    TestResult.unchanged => l10n.testUnchanged,
    TestResult.changed => l10n.testChanged,
    TestResult.tooLong => l10n.testTooLong,
    TestResult.failed => l10n.testFailed,
  };
}

/// Local time such as "17:42" or "5:42 PM", as set in the system.
String formatTime(BuildContext context, DateTime time) {
  final locale = AppLocalizations.of(context).localeName;
  final format = MediaQuery.alwaysUse24HourFormatOf(context)
      ? DateFormat.Hm(locale)
      : DateFormat.jm(locale);
  return format.format(time.toLocal());
}
