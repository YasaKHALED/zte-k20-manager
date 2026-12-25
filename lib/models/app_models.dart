import 'dart:math' as math;

enum DeviceType { phone, tv, laptop, tablet, camera, other }

extension DeviceTypeX on DeviceType {
  String get labelAr {
    switch (this) {
      case DeviceType.phone:
        return 'موبايل';
      case DeviceType.tv:
        return 'شاشة / TV';
      case DeviceType.laptop:
        return 'كمبيوتر / لابتوب';
      case DeviceType.tablet:
        return 'تابلت';
      case DeviceType.camera:
        return 'كاميرا';
      case DeviceType.other:
        return 'جهاز آخر';
    }
  }

  static DeviceType fromString(String? value) {
    return DeviceType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => DeviceType.phone,
    );
  }

  static DeviceType guessFromHostname(String hostname) {
    final lower = hostname.toLowerCase();
    if (lower.contains('tv') ||
        lower.contains('lg') ||
        lower.contains('samsung-tv') ||
        lower.contains('bravia') ||
        lower.contains('roku') ||
        lower.contains('fire') ||
        lower.contains('tcl') ||
        lower.contains('box')) {
      return DeviceType.tv;
    }
    if (lower.contains('desktop') ||
        lower.contains('laptop') ||
        lower.contains('pc') ||
        lower.contains('macbook') ||
        lower.contains('win') ||
        lower.contains('thinkpad')) {
      return DeviceType.laptop;
    }
    if (lower.contains('ipad') ||
        lower.contains('tab') ||
        lower.contains('pad')) {
      return DeviceType.tablet;
    }
    if (lower.contains('cam') ||
        lower.contains('dvr') ||
        lower.contains('nvr') ||
        lower.contains('hik') ||
        lower.contains('ezviz')) {
      return DeviceType.camera;
    }
    if (lower.contains('android') ||
        lower.contains('iphone') ||
        lower.contains('galaxy') ||
        lower.contains('redmi') ||
        lower.contains('oppo') ||
        lower.contains('realme') ||
        lower.contains('vivo') ||
        lower.contains('xiaomi') ||
        lower.contains('huawei') ||
        lower.contains('honor') ||
        lower.contains('poco') ||
        lower.contains('infinix') ||
        lower.contains('tecno') ||
        lower.contains('pixel')) {
      return DeviceType.phone;
    }
    return DeviceType.other;
  }
}

enum AuthMode { auto, sha256Ld, sha256Base64, base64 }

extension AuthModeX on AuthMode {
  String get labelAr {
    switch (this) {
      case AuthMode.auto:
        return 'تلقائي (مُوصى به)';
      case AuthMode.sha256Ld:
        return 'SHA256 + LD (أحدث أجهزة ZTE)';
      case AuthMode.sha256Base64:
        return 'SHA256(Base64)';
      case AuthMode.base64:
        return 'Base64 (نسخ أقدم)';
    }
  }

  static AuthMode fromString(String? value) {
    return AuthMode.values.firstWhere(
      (e) => e.name == value,
      orElse: () => AuthMode.auto,
    );
  }
}

class ManagedDevice {
  const ManagedDevice({
    required this.mac,
    this.customName = '',
    this.hostname = '',
    this.ip = '',
    this.type = DeviceType.phone,
    this.isOnline = false,
    this.isBlocked = false,
    this.quotaGb = 0.0,
    this.usedGb = 0.0,
    this.notes = '',
    this.lastSeen,
    this.isManual = false,
    this.connectedTimeText = '',
  });

  final String mac;
  final String customName;
  final String hostname;
  final String ip;
  final DeviceType type;
  final bool isOnline;
  final bool isBlocked;
  final double quotaGb;
  final double usedGb;
  final String notes;
  final DateTime? lastSeen;
  final bool isManual;
  final String connectedTimeText;

  String get displayName {
    if (customName.trim().isNotEmpty) return customName.trim();
    if (hostname.trim().isNotEmpty &&
        hostname.trim() != '--' &&
        hostname.trim() != '*') {
      return hostname.trim();
    }
    if (mac.isNotEmpty) return 'جهاز ${mac.substring(math.max(0, mac.length - 5))}';
    return 'جهاز غير مسمّى';
  }

  bool get isNamed => customName.trim().isNotEmpty;

  double get quotaRatio {
    if (quotaGb <= 0) return 0;
    return (usedGb / quotaGb).clamp(0.0, 2.0);
  }

  bool get isQuotaExceeded => quotaGb > 0 && usedGb >= quotaGb;
  bool get isQuotaWarning => quotaGb > 0 && usedGb >= quotaGb * 0.8 && usedGb < quotaGb;

  double get remainingQuotaGb => quotaGb <= 0 ? 0 : math.max(0, quotaGb - usedGb);

  static String normalizeMac(String raw) {
    return raw.trim().toUpperCase().replaceAll('-', ':');
  }

  ManagedDevice copyWith({
    String? mac,
    String? customName,
    String? hostname,
    String? ip,
    DeviceType? type,
    bool? isOnline,
    bool? isBlocked,
    double? quotaGb,
    double? usedGb,
    String? notes,
    DateTime? lastSeen,
    bool? isManual,
    String? connectedTimeText,
  }) {
    return ManagedDevice(
      mac: mac ?? this.mac,
      customName: customName ?? this.customName,
      hostname: hostname ?? this.hostname,
      ip: ip ?? this.ip,
      type: type ?? this.type,
      isOnline: isOnline ?? this.isOnline,
      isBlocked: isBlocked ?? this.isBlocked,
      quotaGb: quotaGb ?? this.quotaGb,
      usedGb: usedGb ?? this.usedGb,
      notes: notes ?? this.notes,
      lastSeen: lastSeen ?? this.lastSeen,
      isManual: isManual ?? this.isManual,
      connectedTimeText: connectedTimeText ?? this.connectedTimeText,
    );
  }

  Map<String, dynamic> toJson() => {
        'mac': normalizeMac(mac),
        'customName': customName,
        'hostname': hostname,
        'ip': ip,
        'type': type.name,
        'isOnline': isOnline,
        'isBlocked': isBlocked,
        'quotaGb': quotaGb,
        'usedGb': usedGb,
        'notes': notes,
        'lastSeen': lastSeen?.toIso8601String(),
        'isManual': isManual,
        'connectedTimeText': connectedTimeText,
      };

  factory ManagedDevice.fromJson(Map<String, dynamic> json) {
    return ManagedDevice(
      mac: normalizeMac(json['mac']?.toString() ?? ''),
      customName: json['customName']?.toString() ?? '',
      hostname: json['hostname']?.toString() ?? '',
      ip: json['ip']?.toString() ?? '',
      type: DeviceTypeX.fromString(json['type']?.toString()),
      isOnline: json['isOnline'] == true,
      isBlocked: json['isBlocked'] == true,
      quotaGb: (json['quotaGb'] as num?)?.toDouble() ?? 0.0,
      usedGb: (json['usedGb'] as num?)?.toDouble() ?? 0.0,
      notes: json['notes']?.toString() ?? '',
      lastSeen: json['lastSeen'] != null
          ? DateTime.tryParse(json['lastSeen'].toString())
          : null,
      isManual: json['isManual'] == true,
      connectedTimeText: json['connectedTimeText']?.toString() ?? '',
    );
  }
}

class AppSettings {
  const AppSettings({
    this.routerUrl = 'http://192.168.0.1',
    this.routerPassword = '',
    this.authMode = AuthMode.auto,
    this.packageGb = 225.0,
    this.renewalDay = 15,
    this.alertPercent = 80,
    this.useDecimalGb = true,
    this.isDarkMode = true,
    this.demoMode = false,
    this.baselineUsedGb = 0.0,
    this.baselineRouterBytes = 0,
    this.lastRouterBytes = 0,
    this.lastCycleKey = '',
    this.autoResetOnRenewal = false,
  });

  final String routerUrl;
  final String routerPassword;
  final AuthMode authMode;
  final double packageGb;
  final int renewalDay;
  final int alertPercent;
  final bool useDecimalGb;
  final bool isDarkMode;
  final bool demoMode;
  final double baselineUsedGb;
  final int baselineRouterBytes;
  final int lastRouterBytes;
  final String lastCycleKey;
  final bool autoResetOnRenewal;

  double get bytesPerGb => useDecimalGb ? 1000000000.0 : 1073741824.0;

  String get normalizedRouterUrl {
    var url = routerUrl.trim();
    if (url.isEmpty) return 'http://192.168.0.1';
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'http://$url';
    }
    while (url.endsWith('/')) {
      url = url.substring(0, url.length - 1);
    }
    return url;
  }

  AppSettings copyWith({
    String? routerUrl,
    String? routerPassword,
    AuthMode? authMode,
    double? packageGb,
    int? renewalDay,
    int? alertPercent,
    bool? useDecimalGb,
    bool? isDarkMode,
    bool? demoMode,
    double? baselineUsedGb,
    int? baselineRouterBytes,
    int? lastRouterBytes,
    String? lastCycleKey,
    bool? autoResetOnRenewal,
  }) {
    return AppSettings(
      routerUrl: routerUrl ?? this.routerUrl,
      routerPassword: routerPassword ?? this.routerPassword,
      authMode: authMode ?? this.authMode,
      packageGb: packageGb ?? this.packageGb,
      renewalDay: renewalDay ?? this.renewalDay,
      alertPercent: alertPercent ?? this.alertPercent,
      useDecimalGb: useDecimalGb ?? this.useDecimalGb,
      isDarkMode: isDarkMode ?? this.isDarkMode,
      demoMode: demoMode ?? this.demoMode,
      baselineUsedGb: baselineUsedGb ?? this.baselineUsedGb,
      baselineRouterBytes: baselineRouterBytes ?? this.baselineRouterBytes,
      lastRouterBytes: lastRouterBytes ?? this.lastRouterBytes,
      lastCycleKey: lastCycleKey ?? this.lastCycleKey,
      autoResetOnRenewal: autoResetOnRenewal ?? this.autoResetOnRenewal,
    );
  }

  Map<String, dynamic> toJson() => {
        'routerUrl': routerUrl,
        'routerPassword': routerPassword,
        'authMode': authMode.name,
        'packageGb': packageGb,
        'renewalDay': renewalDay,
        'alertPercent': alertPercent,
        'useDecimalGb': useDecimalGb,
        'isDarkMode': isDarkMode,
        'demoMode': demoMode,
        'baselineUsedGb': baselineUsedGb,
        'baselineRouterBytes': baselineRouterBytes,
        'lastRouterBytes': lastRouterBytes,
        'lastCycleKey': lastCycleKey,
        'autoResetOnRenewal': autoResetOnRenewal,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      routerUrl: json['routerUrl']?.toString() ?? 'http://192.168.0.1',
      routerPassword: json['routerPassword']?.toString() ?? '',
      authMode: AuthModeX.fromString(json['authMode']?.toString()),
      packageGb: ((json['packageGb'] as num?)?.toDouble() ?? 225.0).clamp(1.0, 5000.0),
      renewalDay: ((json['renewalDay'] as num?)?.toInt() ?? 15).clamp(1, 28),
      alertPercent: ((json['alertPercent'] as num?)?.toInt() ?? 80).clamp(10, 99),
      useDecimalGb: json['useDecimalGb'] != false,
      isDarkMode: json['isDarkMode'] != false,
      demoMode: json['demoMode'] == true,
      baselineUsedGb: math.max(0.0, (json['baselineUsedGb'] as num?)?.toDouble() ?? 0.0),
      baselineRouterBytes: math.max(0, (json['baselineRouterBytes'] as num?)?.toInt() ?? 0),
      lastRouterBytes: math.max(0, (json['lastRouterBytes'] as num?)?.toInt() ?? 0),
      lastCycleKey: json['lastCycleKey']?.toString() ?? '',
      autoResetOnRenewal: json['autoResetOnRenewal'] == true,
    );
  }
}

class RouterStation {
  const RouterStation({
    required this.mac,
    this.ip = '',
    this.hostname = '',
    this.connectedTime = '',
  });

  final String mac;
  final String ip;
  final String hostname;
  final String connectedTime;
}

class RouterStatus {
  const RouterStatus({
    this.isReachable = false,
    this.isDemo = false,
    this.isLoggedIn = false,
    this.modelName = 'ZTE K20',
    this.firmwareVersion = '',
    this.customerVersion = '',
    this.networkType = '',
    this.signalBars = 0,
    this.rsrp = '',
    this.wanIp = '',
    this.pppStatus = '',
    this.monthlyRxBytes = 0,
    this.monthlyTxBytes = 0,
    this.realtimeRxBps = 0,
    this.realtimeTxBps = 0,
    this.stations = const [],
    this.blockedMacs = const [],
    this.aclMode = '',
    this.authBranchDetected,
    this.lastUpdated,
    this.errorMessage = '',
    this.rawFields = const {},
  });

  final bool isReachable;
  final bool isDemo;
  final bool isLoggedIn;
  final String modelName;
  final String firmwareVersion;
  final String customerVersion;
  final String networkType;
  final int signalBars;
  final String rsrp;
  final String wanIp;
  final String pppStatus;
  final int monthlyRxBytes;
  final int monthlyTxBytes;
  final int realtimeRxBps;
  final int realtimeTxBps;
  final List<RouterStation> stations;
  final List<String> blockedMacs;
  final String aclMode;
  final int? authBranchDetected;
  final DateTime? lastUpdated;
  final String errorMessage;
  final Map<String, dynamic> rawFields;

  int get totalRouterBytes => monthlyRxBytes + monthlyTxBytes;
}

class RouterActionResult {
  const RouterActionResult({
    required this.success,
    required this.message,
    this.needsWebFallback = false,
    this.rawResponse = '',
  });

  final bool success;
  final String message;
  final bool needsWebFallback;
  final String rawResponse;
}

class BillingCycleInfo {
  const BillingCycleInfo({
    required this.cycleKey,
    required this.cycleStart,
    required this.cycleEnd,
    required this.totalDays,
    required this.elapsedDays,
    required this.daysRemaining,
    required this.packageGb,
    required this.usedGb,
    required this.remainingGb,
    required this.usageRatio,
    required this.dailyBudgetRemaining,
    required this.currentDailyAvg,
    required this.expectedUsedGbByNow,
    required this.isOverPace,
    required this.isAlert,
    required this.isCritical,
    required this.projectedDaysUntilEmpty,
  });

  final String cycleKey;
  final DateTime cycleStart;
  final DateTime cycleEnd;
  final int totalDays;
  final int elapsedDays;
  final int daysRemaining;
  final double packageGb;
  final double usedGb;
  final double remainingGb;
  final double usageRatio;
  final double dailyBudgetRemaining;
  final double currentDailyAvg;
  final double expectedUsedGbByNow;
  final bool isOverPace;
  final bool isAlert;
  final bool isCritical;
  final int? projectedDaysUntilEmpty;

  static String computeCycleKey(DateTime now, int renewalDay) {
    final start = computeCycleStart(now, renewalDay);
    final m = start.month.toString().padLeft(2, '0');
    final d = start.day.toString().padLeft(2, '0');
    return '${start.year}-$m-$d';
  }

  static DateTime computeCycleStart(DateTime now, int renewalDay) {
    final safeDay = renewalDay.clamp(1, 28);
    if (now.day >= safeDay) {
      return DateTime(now.year, now.month, safeDay);
    }
    final prevMonth = now.month == 1 ? 12 : now.month - 1;
    final prevYear = now.month == 1 ? now.year - 1 : now.year;
    return DateTime(prevYear, prevMonth, safeDay);
  }

  static DateTime computeCycleEnd(DateTime cycleStart, int renewalDay) {
    final safeDay = renewalDay.clamp(1, 28);
    final nextMonth = cycleStart.month == 12 ? 1 : cycleStart.month + 1;
    final nextYear = cycleStart.month == 12 ? cycleStart.year + 1 : cycleStart.year;
    return DateTime(nextYear, nextMonth, safeDay);
  }

  static BillingCycleInfo compute({
    required DateTime now,
    required AppSettings settings,
    required int currentRouterBytes,
    required bool isDemo,
    required double demoUsedGb,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final cycleStart = computeCycleStart(today, settings.renewalDay);
    final cycleEnd = computeCycleEnd(cycleStart, settings.renewalDay);
    final cycleKey = computeCycleKey(today, settings.renewalDay);

    final totalDays = math.max(1, cycleEnd.difference(cycleStart).inDays);
    final elapsedDays = math.max(1, today.difference(cycleStart).inDays + 1);
    final daysRemaining = math.max(0, cycleEnd.difference(today).inDays);

    double usedGb;
    if (isDemo) {
      usedGb = demoUsedGb;
    } else {
      final bytesToUse =
          currentRouterBytes > 0 ? currentRouterBytes : settings.lastRouterBytes;
      final deltaBytes = bytesToUse >= settings.baselineRouterBytes
          ? bytesToUse - settings.baselineRouterBytes
          : bytesToUse; // Router counter rolled over or cleared
      final deltaGb =
          bytesToUse > 0 ? (deltaBytes / settings.bytesPerGb) : 0.0;
      usedGb = math.max(0.0, settings.baselineUsedGb + deltaGb);
    }

    final packageGb = math.max(1.0, settings.packageGb);
    final remainingGb = math.max(0.0, packageGb - usedGb);
    final usageRatio = (usedGb / packageGb).clamp(0.0, 1.5);
    final effectiveDaysLeft = math.max(1, daysRemaining);
    final dailyBudgetRemaining = remainingGb / effectiveDaysLeft;
    final currentDailyAvg = usedGb / elapsedDays;
    final expectedUsedGbByNow = packageGb * (elapsedDays / totalDays);
    final isOverPace = usedGb > expectedUsedGbByNow * 1.12;
    final isAlert = usageRatio * 100 >= settings.alertPercent;
    final isCritical = usageRatio >= 0.92;
    final projectedDaysUntilEmpty = currentDailyAvg > 0.05
        ? (remainingGb / currentDailyAvg).floor()
        : null;

    return BillingCycleInfo(
      cycleKey: cycleKey,
      cycleStart: cycleStart,
      cycleEnd: cycleEnd,
      totalDays: totalDays,
      elapsedDays: elapsedDays,
      daysRemaining: daysRemaining,
      packageGb: packageGb,
      usedGb: usedGb,
      remainingGb: remainingGb,
      usageRatio: usageRatio,
      dailyBudgetRemaining: dailyBudgetRemaining,
      currentDailyAvg: currentDailyAvg,
      expectedUsedGbByNow: expectedUsedGbByNow,
      isOverPace: isOverPace,
      isAlert: isAlert,
      isCritical: isCritical,
      projectedDaysUntilEmpty: projectedDaysUntilEmpty,
    );
  }
}

String formatGb(double gb) {
  if (gb >= 100) return gb.toStringAsFixed(1);
  if (gb >= 10) return gb.toStringAsFixed(1);
  return gb.toStringAsFixed(2);
}

String formatSpeed(int bytesPerSec) {
  if (bytesPerSec <= 0) return '0 KB/s';
  final kbps = bytesPerSec / 1000.0;
  if (kbps >= 1000) {
    return '${(kbps / 1000.0).toStringAsFixed(1)} MB/s';
  }
  return '${kbps.toStringAsFixed(0)} KB/s';
}

String formatArabicDate(DateTime dt) {
  const months = [
    '',
    'يناير',
    'فبراير',
    'مارس',
    'أبريل',
    'مايو',
    'يونيو',
    'يوليو',
    'أغسطس',
    'سبتمبر',
    'أكتوبر',
    'نوفمبر',
    'ديسمبر',
  ];
  return '${dt.day} ${months[dt.month]}';
}
