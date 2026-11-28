import 'package:flutter/widgets.dart';

import '../core/identity.dart';
import '../strings.dart';
import 'discovery.dart';
import 'history_store.dart';
import 'native_bridge.dart';
import 'peer_store.dart';
import 'settings_service.dart';
import 'transfer_controller.dart';
import 'transfer_server.dart';

/// Loads stores and starts/stops server + discovery with the app lifecycle.
/// The phone is only visible while the app is open (PRD decision).
class AppRuntime with WidgetsBindingObserver {
  AppRuntime._();
  static final AppRuntime instance = AppRuntime._();

  /// Set by HostSession / JoinSession while a B-mode session is active.
  bool hostActive = false;
  bool joinActive = false;
  bool _paused = false;

  bool get keepAlive => TransferController.instance.active || hostActive || joinActive;

  Future<void> init() async {
    NativeBridge.init();
    await Settings.instance.load();
    S.lang = Settings.instance.lang == 'tr' ? AppLang.tr : AppLang.en;
    await Identity.instance.load();
    await PeerStore.instance.load();
    await HistoryStore.instance.load();
    WidgetsBinding.instance.addObserver(this);
    TransferController.instance.addListener(_onTransferChange);
  }

  Future<void> startServices() async {
    try {
      await TransferServer.instance.start();
    } catch (e) {
      debugPrint('server start failed: $e');
      return;
    }
    await Discovery.instance.start(
        name: Settings.instance.deviceName,
        port: TransferServer.instance.port,
        fp: Identity.instance.fingerprint);
  }

  Future<void> stopServices() async {
    await Discovery.instance.stop();
    await TransferServer.instance.stop();
  }

  /// Re-registers mDNS after a name change.
  Future<void> restartDiscovery() => Discovery.instance.restart(
      name: Settings.instance.deviceName,
      port: TransferServer.instance.port,
      fp: Identity.instance.fingerprint);

  void _onTransferChange() {
    if (_paused && !keepAlive) stopServices();
  }

  /// Called when a host/join session ends while the app is in the background.
  void sessionEnded() {
    if (_paused && !keepAlive) stopServices();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _paused = false;
      startServices();
    } else if (state == AppLifecycleState.paused) {
      _paused = true;
      if (!keepAlive) stopServices();
    }
  }
}
