import 'package:material_ui/material_ui.dart';
import '../models/app_models.dart';
import 'storage_service.dart';
import 'zte_router_service.dart';

class AppController extends ChangeNotifier {
  AppController({
    StorageService? storage,
    ZteRouterService? router,
  })  : _storage = storage ?? StorageService(),
        _router = router ?? ZteRouterService();

  final StorageService _storage;
  final ZteRouterService _router;

  AppSettings _settings = const AppSettings();
  List<ManagedDevice> _devices = [];
  RouterStatus _status = const RouterStatus();
  bool _isInitialized = false;
  bool _isRefreshing = false;
  bool _cycleChangedPendingPrompt = false;
  String _lastToast = '';

  AppSettings get settings => _settings;
  List<ManagedDevice> get devices => List.unmodifiable(_devices);
  RouterStatus get status => _status;
  bool get isInitialized => _isInitialized;
  bool get isRefreshing => _isRefreshing;
  bool get cycleChangedPendingPrompt => _cycleChangedPendingPrompt;
  String get lastToast => _lastToast;

  double get _demoUsedGb => _status.totalRouterBytes / _settings.bytesPerGb;

  BillingCycleInfo get cycleInfo => BillingCycleInfo.compute(
        now: DateTime.now(),
        settings: _settings,
        currentRouterBytes: _status.totalRouterBytes,
        isDemo: _settings.demoMode,
        demoUsedGb: _demoUsedGb,
      );

  double get totalAllocatedQuotaGb =>
      _devices.where((d) => !d.isBlocked).fold(0.0, (a, b) => a + b.quotaGb);

  double get totalTrackedMemberUsedGb =>
      _devices.fold(0.0, (a, b) => a + b.usedGb);

  int get onlineCount => _devices.where((d) => d.isOnline && !d.isBlocked).length;
  int get blockedCount => _devices.where((d) => d.isBlocked).length;
  int get quotaWarningCount =>
      _devices.where((d) => !d.isBlocked && (d.isQuotaWarning || d.isQuotaExceeded)).length;

  Future<void> init() async {
    _settings = await _storage.loadSettings();
    _devices = await _storage.loadDevices();

    final currentCycleKey =
        BillingCycleInfo.computeCycleKey(DateTime.now(), _settings.renewalDay);
    if (_settings.lastCycleKey.isEmpty) {
      _settings = _settings.copyWith(lastCycleKey: currentCycleKey);
      await _storage.saveSettings(_settings);
    } else if (_settings.lastCycleKey != currentCycleKey) {
      if (_settings.autoResetOnRenewal) {
        await startNewCycle(silent: true);
      } else {
        _cycleChangedPendingPrompt = true;
      }
    }

    _isInitialized = true;
    notifyListeners();

    await refreshRouter();
  }

  Future<void> refreshRouter() async {
    if (_isRefreshing) return;
    _isRefreshing = true;
    notifyListeners();

    try {
      if (_settings.demoMode) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        _status = _router.demoStatus();
        if (_devices.isEmpty) {
          _devices = _router.demoSeedDevices();
          await _storage.saveDevices(_devices);
        } else {
          _mergeStationsAndBlocks();
        }
      } else {
        _status = await _router.fetchStatus(_settings);
        if (_status.isReachable) {
          if (_status.totalRouterBytes > 0) {
            _settings = _settings.copyWith(
              lastRouterBytes: _status.totalRouterBytes,
            );
            await _storage.saveSettings(_settings);
          }
          _mergeStationsAndBlocks();
        }
      }
    } finally {
      _isRefreshing = false;
      notifyListeners();
    }
  }

  void _mergeStationsAndBlocks() {
    final now = DateTime.now();
    final onlineMap = <String, RouterStation>{
      for (final st in _status.stations) ManagedDevice.normalizeMac(st.mac): st,
    };
    final blockedSet = {
      for (final m in _status.blockedMacs) ManagedDevice.normalizeMac(m),
    };

    final updated = <ManagedDevice>[];
    final seen = <String>{};

    for (final existing in _devices) {
      final norm = ManagedDevice.normalizeMac(existing.mac);
      seen.add(norm);
      final st = onlineMap[norm];
      final isOnline = st != null;
      final isBlocked = blockedSet.contains(norm) || existing.isBlocked;

      updated.add(existing.copyWith(
        mac: norm,
        ip: st != null && st.ip.isNotEmpty ? st.ip : existing.ip,
        hostname: st != null && st.hostname.isNotEmpty && st.hostname != '--'
            ? st.hostname
            : existing.hostname,
        isOnline: isOnline,
        isBlocked: isBlocked,
        lastSeen: isOnline ? now : existing.lastSeen,
        connectedTimeText: st != null && st.connectedTime.isNotEmpty
            ? st.connectedTime
            : existing.connectedTimeText,
      ));
    }

    // Add newly discovered stations
    for (final st in _status.stations) {
      final norm = ManagedDevice.normalizeMac(st.mac);
      if (seen.contains(norm)) continue;
      seen.add(norm);
      updated.add(ManagedDevice(
        mac: norm,
        hostname: st.hostname,
        ip: st.ip,
        type: DeviceTypeX.guessFromHostname(st.hostname),
        isOnline: true,
        isBlocked: blockedSet.contains(norm),
        lastSeen: now,
        connectedTimeText: st.connectedTime,
      ));
    }

    // Add blocked MACs not yet listed
    for (final mac in blockedSet) {
      if (seen.contains(mac)) continue;
      updated.add(ManagedDevice(
        mac: mac,
        type: DeviceType.other,
        isOnline: false,
        isBlocked: true,
      ));
    }

    updated.sort((a, b) {
      if (a.isOnline != b.isOnline) return a.isOnline ? -1 : 1;
      if (a.isBlocked != b.isBlocked) return a.isBlocked ? 1 : -1;
      return a.displayName.compareTo(b.displayName);
    });

    _devices = updated;
    _storage.saveDevices(_devices);
  }

  Future<void> updateSettings(AppSettings next, {bool refresh = false}) async {
    final cycleDayChanged = next.renewalDay != _settings.renewalDay;
    final urlChanged = next.normalizedRouterUrl != _settings.normalizedRouterUrl;
    if (urlChanged) {
      _router.clearSession();
    }
    _settings = cycleDayChanged
        ? next.copyWith(
            lastCycleKey: BillingCycleInfo.computeCycleKey(
              DateTime.now(),
              next.renewalDay,
            ),
          )
        : next;
    await _storage.saveSettings(_settings);
    notifyListeners();
    if (refresh) {
      await refreshRouter();
    }
  }

  Future<void> toggleDemoMode(bool enabled) async {
    _settings = _settings.copyWith(demoMode: enabled);
    await _storage.saveSettings(_settings);
    if (enabled && _devices.isEmpty) {
      _devices = _router.demoSeedDevices();
      await _storage.saveDevices(_devices);
    }
    if (!enabled) {
      // Remove pure demo seed devices if user exits demo mode and wants clean slate? Keep user's custom entries intact.
      _status = const RouterStatus();
    }
    await refreshRouter();
  }

  Future<void> clearDemoDevicesAndReload() async {
    final demoMacs = _router.demoSeedDevices().map((d) => d.mac).toSet();
    _devices = _devices.where((d) => !demoMacs.contains(d.mac)).toList();
    await _storage.saveDevices(_devices);
    _settings = _settings.copyWith(demoMode: false);
    await _storage.saveSettings(_settings);
    await refreshRouter();
  }

  /// Calibrates the 225 GB package meter with exact reading from My e& / Etisalat app.
  Future<void> calibrateWithCarrier({
    required double valueGb,
    required bool isRemainingValue,
  }) async {
    final usedGb = isRemainingValue
        ? (_settings.packageGb - valueGb).clamp(0.0, _settings.packageGb)
        : valueGb.clamp(0.0, _settings.packageGb * 2);

    final currentBytes = _status.totalRouterBytes > 0
        ? _status.totalRouterBytes
        : _settings.lastRouterBytes;

    _settings = _settings.copyWith(
      baselineUsedGb: usedGb,
      baselineRouterBytes: currentBytes,
      lastRouterBytes: currentBytes,
      lastCycleKey: BillingCycleInfo.computeCycleKey(
        DateTime.now(),
        _settings.renewalDay,
      ),
      demoMode: _settings.demoMode ? false : _settings.demoMode,
    );
    _cycleChangedPendingPrompt = false;
    await _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> startNewCycle({bool silent = false}) async {
    final currentBytes = _status.totalRouterBytes > 0
        ? _status.totalRouterBytes
        : _settings.lastRouterBytes;

    _settings = _settings.copyWith(
      baselineUsedGb: 0.0,
      baselineRouterBytes: currentBytes,
      lastRouterBytes: currentBytes,
      lastCycleKey: BillingCycleInfo.computeCycleKey(
        DateTime.now(),
        _settings.renewalDay,
      ),
    );
    _devices = _devices.map((d) => d.copyWith(usedGb: 0.0)).toList();
    _cycleChangedPendingPrompt = false;

    await _storage.saveSettings(_settings);
    await _storage.saveDevices(_devices);
    if (!silent) {
      _lastToast = 'تم بدء دورة شهرية جديدة وتصفير استهلاك الأعضاء.';
    }
    notifyListeners();
  }

  void dismissCyclePrompt() {
    _cycleChangedPendingPrompt = false;
    _settings = _settings.copyWith(
      lastCycleKey: BillingCycleInfo.computeCycleKey(
        DateTime.now(),
        _settings.renewalDay,
      ),
    );
    _storage.saveSettings(_settings);
    notifyListeners();
  }

  Future<void> upsertDevice(ManagedDevice device) async {
    final norm = ManagedDevice.normalizeMac(device.mac);
    final idx = _devices.indexWhere((d) => d.mac == norm);
    final clean = device.copyWith(mac: norm);
    if (idx >= 0) {
      _devices = [
        ..._devices.sublist(0, idx),
        clean,
        ..._devices.sublist(idx + 1),
      ];
    } else {
      _devices = [clean, ..._devices];
    }
    await _storage.saveDevices(_devices);
    notifyListeners();
  }

  Future<void> deleteDevice(String mac) async {
    final norm = ManagedDevice.normalizeMac(mac);
    _devices = _devices.where((d) => d.mac != norm).toList();
    await _storage.saveDevices(_devices);
    notifyListeners();
  }

  Future<void> addMemberUsage(String mac, double deltaGb) async {
    final norm = ManagedDevice.normalizeMac(mac);
    final idx = _devices.indexWhere((d) => d.mac == norm);
    if (idx < 0) return;
    final d = _devices[idx];
    final nextUsed = (d.usedGb + deltaGb).clamp(0.0, 9999.0);
    await upsertDevice(d.copyWith(usedGb: nextUsed));
  }

  Future<void> setMemberQuota(String mac, double quotaGb) async {
    final norm = ManagedDevice.normalizeMac(mac);
    final idx = _devices.indexWhere((d) => d.mac == norm);
    if (idx < 0) return;
    final d = _devices[idx];
    await upsertDevice(d.copyWith(quotaGb: quotaGb.clamp(0.0, _settings.packageGb)));
  }

  Future<void> distributeQuotasEqually() async {
    final active = _devices.where((d) => !d.isBlocked).toList();
    if (active.isEmpty) return;
    final share = (_settings.packageGb / active.length);
    final rounded = (share * 2).floor() / 2; // round down to nearest 0.5 GB
    _devices = _devices.map((d) {
      if (d.isBlocked) return d;
      return d.copyWith(quotaGb: rounded);
    }).toList();
    await _storage.saveDevices(_devices);
    notifyListeners();
  }

  Future<RouterActionResult> toggleBlockDevice(ManagedDevice device) async {
    final block = !device.isBlocked;
    final result = await _router.setDeviceBlocked(
      settings: _settings,
      mac: device.mac,
      block: block,
      currentBlockedMacs: _devices.where((d) => d.isBlocked).map((d) => d.mac).toList(),
      lastRawFields: _status.rawFields,
    );

    // Update local state so user tracks who is blocked even if router requires manual WebUI click.
    await upsertDevice(device.copyWith(
      isBlocked: block,
      isOnline: block ? false : device.isOnline,
    ));
    return result;
  }

  Future<RouterActionResult> testLogin() {
    return _router.login(
      baseUrl: _settings.normalizedRouterUrl,
      password: _settings.routerPassword,
      authMode: _settings.authMode,
    );
  }

  Future<RouterActionResult> rebootRouter() {
    return _router.rebootRouter(_settings);
  }

  Future<String> runDiagnostics() {
    return _router.runDiagnostics(_settings);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }
}
