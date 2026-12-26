import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../core/ean.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/page_shortcuts.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/value_labels.dart';
import '../../network/pairing/invitation.dart';
import 'scan_camera.dart';
import 'scan_filter.dart';

/// Reads EANs with the camera or typed by hand (B-40 to B-47).
class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key, this.onEan, this.now = DateTime.now})
    : target = ScanTarget.product;

  /// Reads QR codes only. Closes and returns the text of the first one that is
  /// an invitation (B-57).
  const ScannerPage.invitation({super.key, this.now = DateTime.now})
    : target = ScanTarget.invitation,
      onEan = null;

  final ScanTarget target;

  /// Called for one EAN after the other, while the page stays open. Without
  /// it, the page closes and returns the first EAN. Must not throw.
  final Future<void> Function(String ean)? onEan;
  final DateTime Function() now;

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> with WidgetsBindingObserver {
  final TextEditingController _text = TextEditingController();
  final FocusNode _textFocus = FocusNode();
  late final ScanFilter _filter = ScanFilter(now: widget.now);

  /// Null while it is off.
  ScanCamera? _camera;
  StreamSubscription<String>? _codes;
  ScanCameraStatus? _status;

  bool _isAppVisible = true;

  /// Whether the area is selected and no other page covers this one.
  bool _isPageVisible = false;
  bool _isBusy = false;
  bool _isClosing = false;
  EanError? _error;

  /// Whether the last QR code was something else.
  bool _isNoInvitation = false;

  bool get _isForInvitation => widget.target == ScanTarget.invitation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _isPageVisible =
        Visibility.of(context) && (ModalRoute.isCurrentOf(context) ?? true);
    _updateCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _turnOff();
    _text.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _isAppVisible = false;
      case AppLifecycleState.resumed:
        _isAppVisible = true;
        // Maybe the user has allowed the camera in the meantime.
        if (_status
            case ScanCameraStatus.denied ||
                ScanCameraStatus.missing ||
                ScanCameraStatus.failed) {
          _turnOff();
        }
      case AppLifecycleState.inactive:
        // Also while the system asks for permission.
        return;
    }
    setState(_updateCamera);
  }

  /// Turns the camera on or off, as needed right now (B-41).
  void _updateCamera() {
    final isNeeded = _isAppVisible && _isPageVisible && !_isClosing;
    if (!isNeeded) return _turnOff();
    if (_camera != null) return;
    final camera = _camera = AppServicesScope.servicesOf(context)
        .createCamera(widget.target);
    _status = camera.state.value.status;
    camera.state.addListener(_onCameraState);
    _codes = camera.codes.listen(_onCode);
    if (_status == ScanCameraStatus.running) _filter.resume();
  }

  void _turnOff() {
    final camera = _camera;
    if (camera == null) return;
    _camera = null;
    _status = null;
    _filter.pause();
    camera.state.removeListener(_onCameraState);
    unawaited(_codes?.cancel());
    unawaited(camera.dispose().catchError((Object _) {}));
  }

  void _onCameraState() {
    final status = _camera!.state.value.status;
    if (status == ScanCameraStatus.running && _status != status) {
      _filter.resume();
    }
    setState(() => _status = status);
  }

  void _onCode(String code) {
    if (_isForInvitation) return _onInvitation(code);
    final ean = _filter.accept(code, isBusy: _isBusy || _isClosing);
    if (ean == null) return;
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      unawaited(HapticFeedback.vibrate());
    }
    unawaited(_handle(ean));
  }

  void _onInvitation(String code) {
    if (_isClosing) return;
    if (Invitation.tryParse(code) == null) {
      if (!_isNoInvitation) setState(() => _isNoInvitation = true);
      return;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      unawaited(HapticFeedback.vibrate());
    }
    setState(() {
      _isClosing = true;
      _updateCamera();
    });
    Navigator.of(context).pop(code);
  }

  Future<void> _handle(String ean) async {
    final onEan = widget.onEan;
    if (onEan == null) {
      setState(() {
        _isClosing = true;
        _updateCamera();
      });
      return Navigator.of(context).pop(ean);
    }
    setState(() => _isBusy = true);
    await onEan(ean);
    if (mounted) setState(() => _isBusy = false);
  }

  void _submit() {
    if (_isBusy || _isClosing) return;
    final (value: ean, :error) = parseEan(_text.text);
    setState(() => _error = error);
    if (ean == null) return _textFocus.requestFocus();
    _text.clear();
    unawaited(_handle(ean));
  }

  /// "Done" on the keyboard. In an empty field it closes the keyboard of the
  /// iPhone, as on the shopping list (B-08).
  void _onDone() {
    if (defaultTargetPlatform == TargetPlatform.iOS &&
        _text.text.trim().isEmpty) {
      setState(() => _error = null);
      return _textFocus.unfocus();
    }
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isTorchOn = _camera?.state.value.isTorchOn;
    return PageShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).maybePop(),
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isForInvitation ? l10n.invitationScan : l10n.scan),
          actions: [
            if (isTorchOn != null)
              IconButton(
                onPressed: () => _camera?.toggleTorch(),
                isSelected: isTorchOn,
                tooltip: isTorchOn ? l10n.torchOff : l10n.torchOn,
                icon: Icon(isTorchOn ? Icons.flash_on : Icons.flash_off),
              ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              // Above the camera, where messages do not cover it.
              if (!_isForInvitation)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    controller: _text,
                    focusNode: _textFocus,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.eanType,
                      errorText: _error?.label(l10n),
                      errorMaxLines: 3,
                      suffixIcon: IconButton(
                        onPressed: _submit,
                        tooltip: l10n.eanUse,
                        icon: const Icon(Icons.check),
                      ),
                    ),
                    onChanged: (_) => setState(() => _error = null),
                    onEditingComplete: () {},
                    onSubmitted: (_) => _onDone(),
                  ),
                ),
              Expanded(child: _view(l10n)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _view(AppLocalizations l10n) {
    final camera = _camera;
    if (camera == null) return const ColoredBox(color: Colors.black);
    final typingHint = _isForInvitation
        ? l10n.cameraInvitationHint
        : l10n.cameraMissingHint;
    final error = switch (_status) {
      ScanCameraStatus.denied => EmptyState(
        icon: Icons.no_photography_outlined,
        text: l10n.cameraDenied,
        hint: _isForInvitation ? l10n.cameraAllowHint : l10n.cameraDeniedHint,
      ),
      ScanCameraStatus.missing => EmptyState(
        icon: Icons.no_photography_outlined,
        text: l10n.cameraMissing,
        hint: typingHint,
      ),
      ScanCameraStatus.failed => EmptyState(
        icon: Icons.error_outline,
        text: l10n.cameraFailed,
        hint: typingHint,
      ),
      _ => null,
    };
    if (error != null) return Semantics(liveRegion: true, child: error);
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: Colors.black),
        camera.buildPreview(context),
        Align(
          alignment: Alignment.topCenter,
          child: Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.black54,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Semantics(
              liveRegion: _isNoInvitation,
              child: Text(
                _status != ScanCameraStatus.running
                    ? l10n.cameraStarting
                    : !_isForInvitation
                    ? l10n.scanHint
                    : _isNoInvitation
                    ? l10n.scanNoInvitation
                    : l10n.scanInvitationHint,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
