import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import '../models/app_models.dart';

class ZteRouterService {
  ZteRouterService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final Map<String, String> _cookies = {};
  int? _detectedAuthBranch;

  static const _statusFields = [
    'wa_inner_version',
    'cr_version',
    'hardware_version',
    'model_name',
    'network_type',
    'network_provider',
    'network_signalbar',
    'signalbar',
    'lte_rsrp',
    'Z5g_rsrp',
    'ppp_status',
    'wan_ipaddr',
    'monthly_rx_bytes',
    'monthly_tx_bytes',
    'flux_monthly_rx_bytes',
    'flux_monthly_tx_bytes',
    'total_rx_bytes',
    'total_tx_bytes',
    'realtime_rx_thrpt',
    'realtime_tx_thrpt',
    'realtime_rx_bytes',
    'realtime_tx_bytes',
    'data_volume_limit_switch',
    'data_volume_limit_size',
    'data_volume_alert_percent',
    'flux_clear_date',
    'flux_auto_clear_flow_data_switch',
    'station_list',
    'wifi_access_sta_num',
    'acl_mode',
    'black_list',
    'white_list',
    'mac_filter_mode',
    'mac_filter_list',
    'wifi_mac_filter_mode',
    'wifi_mac_black_list',
    'loginfo',
  ];

  void clearSession() {
    _cookies.clear();
  }

  Map<String, String> _headers(String baseUrl, {bool isPost = false}) {
    final headers = <String, String>{
      'Referer': '$baseUrl/index.html',
      'Origin': baseUrl,
      'X-Requested-With': 'XMLHttpRequest',
      'Accept': 'application/json, text/javascript, */*; q=0.01',
    };
    if (isPost) {
      headers['Content-Type'] = 'application/x-www-form-urlencoded; charset=UTF-8';
    }
    if (_cookies.isNotEmpty) {
      headers['Cookie'] =
          _cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
    }
    return headers;
  }

  void _captureCookies(http.Response response) {
    final rawSetCookie = response.headers['set-cookie'];
    if (rawSetCookie == null || rawSetCookie.isEmpty) return;

    // Split multiple Set-Cookie headers while preserving Expires dates containing commas.
    final parts = rawSetCookie.split(RegExp(r',(?=\s*[A-Za-z0-9_\-]+=)'));
    for (final part in parts) {
      final firstSegment = part.split(';').first.trim();
      final eq = firstSegment.indexOf('=');
      if (eq <= 0) continue;
      final key = firstSegment.substring(0, eq).trim();
      final value = firstSegment.substring(eq + 1).trim();
      if (value.isNotEmpty) {
        _cookies[key] = value;
      }
    }
  }

  Future<Map<String, dynamic>?> _getCmd(
    String baseUrl,
    List<String> fields, {
    Duration timeout = const Duration(seconds: 5),
  }) async {
    final uri = Uri.parse(
      '$baseUrl/goform/goform_get_cmd_process'
      '?isTest=false&cmd=${Uri.encodeQueryComponent(fields.join(','))}&multi_data=1',
    );
    final res = await _client
        .get(uri, headers: _headers(baseUrl))
        .timeout(timeout);
    _captureCookies(res);
    if (res.statusCode != 200 || res.body.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<http.Response> _postCmd(
    String baseUrl,
    Map<String, String> body, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    final uri = Uri.parse('$baseUrl/goform/goform_set_cmd_process');
    final encoded = body.entries
        .map((e) =>
            '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final res = await _client
        .post(uri, headers: _headers(baseUrl, isPost: true), body: encoded)
        .timeout(timeout);
    _captureCookies(res);
    return res;
  }

  String _sha256Upper(String input) {
    return sha256.convert(utf8.encode(input)).toString().toUpperCase();
  }

  String _md5Lower(String input) {
    return md5.convert(utf8.encode(input)).toString().toLowerCase();
  }

  Future<int?> detectAuthBranch(String baseUrl) async {
    try {
      final uri = Uri.parse('$baseUrl/js/config/config.js');
      final res = await _client
          .get(uri, headers: _headers(baseUrl))
          .timeout(const Duration(seconds: 4));
      if (res.statusCode == 200 && res.body.isNotEmpty) {
        final match = RegExp(
          r'WEB_ATTR_IF_SUPPORT_SHA256\s*[:=]\s*["' "'" r']?([012])',
        ).firstMatch(res.body);
        if (match != null) {
          _detectedAuthBranch = int.tryParse(match.group(1)!);
          return _detectedAuthBranch;
        }
      }
    } catch (_) {}
    return _detectedAuthBranch;
  }

  Future<String> _computeAdToken(String baseUrl, int authBranch) async {
    final data = await _getCmd(baseUrl, ['wa_inner_version', 'cr_version', 'RD']);
    if (data == null) return '';
    final wa = data['wa_inner_version']?.toString() ?? '';
    final cr = data['cr_version']?.toString() ?? '';
    final rd = data['RD']?.toString() ?? '';
    if (rd.isEmpty) return '';
    if (authBranch == 2) {
      return _sha256Upper('${_sha256Upper('$wa$cr')}$rd');
    }
    return _md5Lower('${_md5Lower('$wa$cr')}$rd');
  }

  int _resolveAuthBranch(AuthMode mode, String ld) {
    switch (mode) {
      case AuthMode.sha256Ld:
        return 2;
      case AuthMode.sha256Base64:
        return 1;
      case AuthMode.base64:
        return 0;
      case AuthMode.auto:
        if (_detectedAuthBranch != null) return _detectedAuthBranch!;
        return ld.isNotEmpty ? 2 : 0;
    }
  }

  /// Performs ONE safe login attempt (never sprays retries to avoid ZTE 5-try lockout).
  Future<RouterActionResult> login({
    required String baseUrl,
    required String password,
    required AuthMode authMode,
  }) async {
    if (password.trim().isEmpty) {
      return const RouterActionResult(
        success: false,
        message: 'من فضلك اكتب باسورد إعدادات الراوتر في تبويب الإعدادات أولاً.',
      );
    }

    try {
      await detectAuthBranch(baseUrl);
      final pre = await _getCmd(baseUrl, ['LD', 'loginfo', 'wa_inner_version']);
      if (pre == null) {
        return const RouterActionResult(
          success: false,
          message: 'تعذّر الوصول إلى الراوتر. تأكد إنك متصل بشبكة الواي فاي.',
        );
      }

      if (pre['loginfo']?.toString().toLowerCase() == 'ok') {
        return const RouterActionResult(
          success: true,
          message: 'تم تسجيل الدخول بالفعل.',
        );
      }

      final ld = pre['LD']?.toString() ?? '';
      final branch = _resolveAuthBranch(authMode, ld);

      String encodedPassword;
      if (branch == 2) {
        encodedPassword = _sha256Upper('${_sha256Upper(password)}$ld');
      } else if (branch == 1) {
        encodedPassword = _sha256Upper(base64Encode(utf8.encode(password)));
      } else {
        encodedPassword = base64Encode(utf8.encode(password));
      }

      final ad = await _computeAdToken(baseUrl, branch);
      final payload = <String, String>{
        'isTest': 'false',
        'goformId': 'LOGIN',
        'password': encodedPassword,
        if (ad.isNotEmpty) 'AD': ad,
      };

      final res = await _postCmd(baseUrl, payload);
      final body = res.body.trim();
      Map<String, dynamic>? json;
      try {
        final decoded = jsonDecode(body);
        if (decoded is Map<String, dynamic>) json = decoded;
      } catch (_) {}

      final resultVal = json?['result']?.toString().toLowerCase() ?? '';
      if (resultVal == '0' || resultVal == 'success') {
        // Verify loginfo
        final check = await _getCmd(baseUrl, ['loginfo']);
        final ok = check?['loginfo']?.toString().toLowerCase() == 'ok';
        return RouterActionResult(
          success: true,
          message: ok
              ? 'تم تسجيل الدخول للراوتر بنجاح.'
              : 'قبل الراوتر طلب الدخول (نمط $branch).',
          rawResponse: body,
        );
      }

      if (resultVal == '3' || body.contains('lock')) {
        return RouterActionResult(
          success: false,
          message:
              'الراوتر مقفول مؤقتاً بسبب محاولات دخول خاطئة. انتظر 5 دقائق ثم جرّب مرة واحدة.',
          rawResponse: body,
        );
      }

      return RouterActionResult(
        success: false,
        message:
            'فشل تسجيل الدخول (نمط المصادقة $branch). تأكد من باسورد الراوتر أو غيّر نمط المصادقة في الإعدادات. انتبه: 5 محاولات خاطئة تقفل الدخول 5 دقائق.',
        rawResponse: body,
      );
    } on TimeoutException {
      return const RouterActionResult(
        success: false,
        message: 'انتهت مهلة الاتصال بالراوتر. تأكد إنك على واي فاي راوتر K20.',
      );
    } catch (e) {
      return RouterActionResult(
        success: false,
        message: 'خطأ في الاتصال بالراوتر: $e',
      );
    }
  }

  Future<RouterStatus> fetchStatus(AppSettings settings) async {
    final baseUrl = settings.normalizedRouterUrl;
    try {
      final data = await _getCmd(baseUrl, _statusFields);
      if (data == null) {
        return RouterStatus(
          isReachable: false,
          lastUpdated: DateTime.now(),
          errorMessage:
              'تعذّر قراءة بيانات الراوتر من $baseUrl. تأكد إنك متصل بالواي فاي الخاص بالراوتر.',
        );
      }

      final rxMonthly = _firstPositiveInt([
        data['flux_monthly_rx_bytes'],
        data['monthly_rx_bytes'],
        data['total_rx_bytes'],
      ]);
      final txMonthly = _firstPositiveInt([
        data['flux_monthly_tx_bytes'],
        data['monthly_tx_bytes'],
        data['total_tx_bytes'],
      ]);

      final rxThrpt = _toInt(data['realtime_rx_thrpt']);
      final txThrpt = _toInt(data['realtime_tx_thrpt']);

      final stations = _parseStations(data['station_list']);
      final blockedMacs = _parseMacList([
        data['black_list'],
        data['wifi_mac_black_list'],
        data['mac_filter_list'],
      ]);

      final aclMode = _firstNonEmpty([
        data['acl_mode'],
        data['mac_filter_mode'],
        data['wifi_mac_filter_mode'],
      ]);

      final wa = data['wa_inner_version']?.toString() ?? '';
      final model = _firstNonEmpty([data['model_name'], 'ZTE K20']);
      final netType = _firstNonEmpty([data['network_type'], '4G']);
      final bars = _firstPositiveInt([
        data['network_signalbar'],
        data['signalbar'],
      ]);
      final rsrp = _firstNonEmpty([data['lte_rsrp'], data['Z5g_rsrp']]);

      return RouterStatus(
        isReachable: true,
        isDemo: false,
        isLoggedIn: data['loginfo']?.toString().toLowerCase() == 'ok',
        modelName: model,
        firmwareVersion: wa,
        customerVersion: data['cr_version']?.toString() ?? '',
        networkType: netType,
        signalBars: bars.clamp(0, 5),
        rsrp: rsrp,
        wanIp: data['wan_ipaddr']?.toString() ?? '',
        pppStatus: data['ppp_status']?.toString() ?? '',
        monthlyRxBytes: rxMonthly,
        monthlyTxBytes: txMonthly,
        realtimeRxBps: rxThrpt,
        realtimeTxBps: txThrpt,
        stations: stations,
        blockedMacs: blockedMacs,
        aclMode: aclMode,
        authBranchDetected: _detectedAuthBranch,
        lastUpdated: DateTime.now(),
        rawFields: data,
      );
    } on TimeoutException {
      return RouterStatus(
        isReachable: false,
        lastUpdated: DateTime.now(),
        errorMessage:
            'الراوتر لم يستجب ($baseUrl). تأكد إن موبايلك متصل بواي فاي ZTE K20 مش بالداتا.',
      );
    } catch (e) {
      return RouterStatus(
        isReachable: false,
        lastUpdated: DateTime.now(),
        errorMessage: 'تعذّر الاتصال بالراوتر: $e',
      );
    }
  }

  /// Tries to add or remove a MAC address in the router's blacklist/MAC filter.
  /// Returns `needsWebFallback: true` if firmware uses a customized endpoint.
  Future<RouterActionResult> setDeviceBlocked({
    required AppSettings settings,
    required String mac,
    required bool block,
    required List<String> currentBlockedMacs,
    required Map<String, dynamic> lastRawFields,
  }) async {
    final normalized = ManagedDevice.normalizeMac(mac);
    final baseUrl = settings.normalizedRouterUrl;

    if (settings.demoMode) {
      return RouterActionResult(
        success: true,
        message: block
            ? 'تم حظر الجهاز في الوضع التجريبي.'
            : 'تم فك حظر الجهاز في الوضع التجريبي.',
      );
    }

    if (settings.routerPassword.trim().isEmpty) {
      return const RouterActionResult(
        success: false,
        needsWebFallback: true,
        message:
            'اكتب باسورد إعدادات الراوتر في تبويب الإعدادات عشان التطبيق يقدر يرسل أمر الحظر، أو افتح صفحة الراوتر يدوياً.',
      );
    }

    final loginRes = await login(
      baseUrl: baseUrl,
      password: settings.routerPassword,
      authMode: settings.authMode,
    );
    if (!loginRes.success) {
      return RouterActionResult(
        success: false,
        needsWebFallback: true,
        message: loginRes.message,
        rawResponse: loginRes.rawResponse,
      );
    }

    final updated = <String>{
      ...currentBlockedMacs.map(ManagedDevice.normalizeMac),
    };
    if (block) {
      updated.add(normalized);
    } else {
      updated.remove(normalized);
    }
    final listValue = updated.join(';');

    final branch = _resolveAuthBranch(settings.authMode, '1');
    final ad = await _computeAdToken(baseUrl, branch);

    // Choose command matching whichever MAC filter field exists on this firmware.
    final candidates = <Map<String, String>>[];
    if (lastRawFields.containsKey('acl_mode') ||
        lastRawFields.containsKey('black_list')) {
      candidates.add({
        'isTest': 'false',
        'goformId': 'ACL_MODE',
        'acl_mode': updated.isEmpty ? '0' : '2', // 2 = blacklist on ZTE WebUI
        'black_list': listValue,
        if (ad.isNotEmpty) 'AD': ad,
      });
    }
    candidates.add({
      'isTest': 'false',
      'goformId': 'WIFI_MAC_FILTER',
      'mac_filter_mode': updated.isEmpty ? '0' : '2',
      'mac_filter_list': listValue,
      if (ad.isNotEmpty) 'AD': ad,
    });

    final logs = <String>[];
    for (final cmd in candidates) {
      try {
        final res = await _postCmd(baseUrl, cmd);
        final body = res.body.trim();
        logs.add('${cmd['goformId']} => $body');
        if (body.contains('"result":"success"') ||
            body.contains('"result": "success"') ||
            body.contains('"result":"0"') ||
            body.contains('"result":0')) {
          return RouterActionResult(
            success: true,
            message: block
                ? 'تم إرسال أمر حظر الجهاز ($normalized) للراوتر بنجاح.'
                : 'تم إرسال أمر فك حظر الجهاز ($normalized) للراوتر بنجاح.',
            rawResponse: body,
          );
        }
      } catch (e) {
        logs.add('${cmd['goformId']} ERR => $e');
      }
    }

    return RouterActionResult(
      success: false,
      needsWebFallback: true,
      message:
          'تم حفظ الحالة محلياً في التطبيق، لكن نسخة سوفتوير اتصالات على راوترك رفضت أمر الحظر التلقائي. انسخ الـ MAC وافتح صفحة الراوتر لتفعيله من MAC Filter، أو ابعتلنا تقرير الفحص عشان نظبط الأمر لنسختك.',
      rawResponse: logs.join('\n'),
    );
  }

  Future<RouterActionResult> rebootRouter(AppSettings settings) async {
    final baseUrl = settings.normalizedRouterUrl;
    if (settings.demoMode) {
      return const RouterActionResult(
        success: true,
        message: 'تمت محاكاة إعادة تشغيل الراوتر (الوضع التجريبي).',
      );
    }

    final loginRes = await login(
      baseUrl: baseUrl,
      password: settings.routerPassword,
      authMode: settings.authMode,
    );
    if (!loginRes.success) return loginRes;

    try {
      final branch = _resolveAuthBranch(settings.authMode, '1');
      final ad = await _computeAdToken(baseUrl, branch);
      final res = await _postCmd(baseUrl, {
        'isTest': 'false',
        'goformId': 'REBOOT_DEVICE',
        if (ad.isNotEmpty) 'AD': ad,
      });
      final body = res.body.trim();
      if (body.contains('success') || body.contains('"result":0') || body.contains('"0"')) {
        clearSession();
        return RouterActionResult(
          success: true,
          message: 'بدأ الراوتر في إعادة التشغيل الآن. انتظر دقيقة واحدة.',
          rawResponse: body,
        );
      }
      // Try alternate REBOOT goformId
      final res2 = await _postCmd(baseUrl, {
        'isTest': 'false',
        'goformId': 'REBOOT',
        if (ad.isNotEmpty) 'AD': ad,
      });
      final body2 = res2.body.trim();
      if (body2.contains('success') || body2.contains('"result":0') || body2.contains('"0"')) {
        clearSession();
        return RouterActionResult(
          success: true,
          message: 'بدأ الراوتر في إعادة التشغيل الآن. انتظر دقيقة واحدة.',
          rawResponse: body2,
        );
      }
      return RouterActionResult(
        success: false,
        needsWebFallback: true,
        message: 'الراوتر لم يقبل أمر إعادة التشغيل التلقائي. يمكنك فعله من صفحة الراوتر.',
        rawResponse: '$body | $body2',
      );
    } catch (e) {
      return RouterActionResult(
        success: false,
        message: 'تعذّر إرسال أمر إعادة التشغيل: $e',
      );
    }
  }

  /// Collects a safe diagnostic JSON report (without passwords) to verify exact K20 firmware fields.
  Future<String> runDiagnostics(AppSettings settings) async {
    final baseUrl = settings.normalizedRouterUrl;
    final report = <String, dynamic>{
      'timestamp': DateTime.now().toIso8601String(),
      'routerUrl': baseUrl,
      'appPackage': 'eg.zte.k20_manager',
      'authModeSelected': settings.authMode.name,
    };

    try {
      final branch = await detectAuthBranch(baseUrl);
      report['WEB_ATTR_IF_SUPPORT_SHA256'] = branch ?? 'not_found';
    } catch (e) {
      report['configJsError'] = e.toString();
    }

    try {
      final data = await _getCmd(baseUrl, [
        ..._statusFields,
        'RD',
        'LD',
        'wifi_mac_filter_list',
        'firewall_switch',
        'lan_ipaddr',
        'dhcp_clients',
      ]);
      if (data == null) {
        report['statusError'] = 'لا يوجد رد JSON من الراوتر على $baseUrl';
      } else {
        // Redact LD/RD values (keep presence flags only) for clean sharing.
        final sanitized = <String, dynamic>{};
        data.forEach((key, value) {
          if (key == 'LD' || key == 'RD') {
            sanitized[key] = value.toString().isNotEmpty ? '<present>' : '<empty>';
          } else {
            sanitized[key] = value;
          }
        });
        report['fields'] = sanitized;
      }
    } catch (e) {
      report['statusError'] = e.toString();
    }

    return const JsonEncoder.withIndent('  ').convert(report);
  }

  RouterStatus demoStatus() {
    return RouterStatus(
      isReachable: true,
      isDemo: true,
      isLoggedIn: true,
      modelName: 'ZTE K20 (تجريبي)',
      firmwareVersion: 'ETISALAT_K20_DEMO',
      customerVersion: 'DEMO_V1',
      networkType: '4G LTE+',
      signalBars: 4,
      rsrp: '-86',
      wanIp: '10.142.88.21',
      pppStatus: 'ipv4_connected',
      monthlyRxBytes: 74200000000,
      monthlyTxBytes: 9600000000,
      realtimeRxBps: 1850000,
      realtimeTxBps: 240000,
      stations: const [
        RouterStation(
          mac: 'A4:50:46:11:22:33',
          ip: '192.168.0.101',
          hostname: 'Redmi-Note-13',
          connectedTime: '4 س 20 د',
        ),
        RouterStation(
          mac: 'D8:BB:2C:44:55:66',
          ip: '192.168.0.104',
          hostname: 'Samsung-SmartTV',
          connectedTime: '6 س 10 د',
        ),
        RouterStation(
          mac: '7C:2A:31:77:88:99',
          ip: '192.168.0.108',
          hostname: 'DESKTOP-OFFICE',
          connectedTime: '2 س 05 د',
        ),
        RouterStation(
          mac: 'F4:F5:D8:AA:BB:CC',
          ip: '192.168.0.112',
          hostname: 'iPhone',
          connectedTime: '55 د',
        ),
      ],
      blockedMacs: const ['62:19:88:DE:AD:01'],
      aclMode: '2',
      authBranchDetected: 2,
      lastUpdated: DateTime.now(),
      rawFields: const {'demo': true},
    );
  }

  List<ManagedDevice> demoSeedDevices() {
    final now = DateTime.now();
    return [
      ManagedDevice(
        mac: 'A4:50:46:11:22:33',
        customName: 'موبايلي (الأدمن)',
        hostname: 'Redmi-Note-13',
        ip: '192.168.0.101',
        type: DeviceType.phone,
        isOnline: true,
        quotaGb: 55,
        usedGb: 21.4,
        lastSeen: now,
        connectedTimeText: '4 س 20 د',
      ),
      ManagedDevice(
        mac: 'D8:BB:2C:44:55:66',
        customName: 'شاشة الصالة',
        hostname: 'Samsung-SmartTV',
        ip: '192.168.0.104',
        type: DeviceType.tv,
        isOnline: true,
        quotaGb: 70,
        usedGb: 34.8,
        lastSeen: now,
        connectedTimeText: '6 س 10 د',
      ),
      ManagedDevice(
        mac: '7C:2A:31:77:88:99',
        customName: 'لابتوب الشغل',
        hostname: 'DESKTOP-OFFICE',
        ip: '192.168.0.108',
        type: DeviceType.laptop,
        isOnline: true,
        quotaGb: 60,
        usedGb: 18.0,
        lastSeen: now,
        connectedTimeText: '2 س 05 د',
      ),
      ManagedDevice(
        mac: 'F4:F5:D8:AA:BB:CC',
        customName: 'موبايل أختي',
        hostname: 'iPhone',
        ip: '192.168.0.112',
        type: DeviceType.phone,
        isOnline: true,
        quotaGb: 40,
        usedGb: 9.6,
        lastSeen: now,
        connectedTimeText: '55 د',
      ),
      ManagedDevice(
        mac: '62:19:88:DE:AD:01',
        customName: 'جهاز غير معروف',
        hostname: '--',
        ip: '192.168.0.119',
        type: DeviceType.other,
        isOnline: false,
        isBlocked: true,
        quotaGb: 0,
        usedGb: 0,
        notes: 'تم الحظر بعد استهلاك غير مصرح به',
        lastSeen: now.subtract(const Duration(hours: 9)),
      ),
    ];
  }

  List<RouterStation> _parseStations(dynamic raw) {
    final result = <RouterStation>[];
    if (raw == null) return result;

    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          final mac = ManagedDevice.normalizeMac(
            (item['mac_addr'] ?? item['mac'] ?? '').toString(),
          );
          if (mac.isEmpty) continue;
          result.add(RouterStation(
            mac: mac,
            ip: (item['ip_addr'] ?? item['ip'] ?? '').toString(),
            hostname: (item['hostname'] ?? item['name'] ?? '').toString(),
            connectedTime: (item['connected_time'] ?? item['connect_time'] ?? '').toString(),
          ));
        }
      }
      return result;
    }

    final text = raw.toString().trim();
    if (text.isEmpty) return result;

    if (text.startsWith('[')) {
      try {
        final decoded = jsonDecode(text);
        if (decoded is List) return _parseStations(decoded);
      } catch (_) {}
    }

    // Some ZTE firmwares encode station_list as semicolon/comma rows
    for (final row in text.split(';')) {
      final cleaned = row.trim();
      if (cleaned.isEmpty) continue;
      final parts = cleaned.split(',');
      final macCandidate = parts.firstWhere(
        (p) => RegExp(r'([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}').hasMatch(p),
        orElse: () => '',
      );
      if (macCandidate.isEmpty) continue;
      result.add(RouterStation(
        mac: ManagedDevice.normalizeMac(macCandidate),
        ip: parts.firstWhere(
          (p) => p.contains('.'),
          orElse: () => '',
        ),
        hostname: parts.isNotEmpty && !parts.first.contains(':')
            ? parts.first
            : '',
      ));
    }
    return result;
  }

  List<String> _parseMacList(List<dynamic> sources) {
    final macs = <String>{};
    final regex = RegExp(r'([0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}');
    for (final src in sources) {
      if (src == null) continue;
      final text = src.toString();
      for (final match in regex.allMatches(text)) {
        macs.add(ManagedDevice.normalizeMac(match.group(0)!));
      }
    }
    return macs.toList();
  }

  int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    final cleaned = value.toString().trim();
    if (cleaned.isEmpty) return 0;
    return int.tryParse(cleaned) ?? double.tryParse(cleaned)?.toInt() ?? 0;
  }

  int _firstPositiveInt(List<dynamic> values) {
    for (final v in values) {
      final parsed = _toInt(v);
      if (parsed > 0) return parsed;
    }
    return 0;
  }

  String _firstNonEmpty(List<dynamic> values) {
    for (final v in values) {
      final s = v?.toString().trim() ?? '';
      if (s.isNotEmpty && s != '--') return s;
    }
    return '';
  }

  void dispose() {
    _client.close();
  }
}
