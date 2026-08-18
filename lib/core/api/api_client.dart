import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('Initialize SharedPreferences in main.dart');
});

const String defaultServerUrl = 'http://100.117.249.112:7788';
const String defaultAuthToken = '50de70af01a2f3782082a3a3077f2e9b';

class ServerSettings {
  final String serverUrl;
  final String authToken;

  const ServerSettings({
    required this.serverUrl,
    required this.authToken,
  });

  ServerSettings copyWith({
    String? serverUrl,
    String? authToken,
  }) {
    return ServerSettings(
      serverUrl: serverUrl ?? this.serverUrl,
      authToken: authToken ?? this.authToken,
    );
  }
}

class SettingsNotifier extends StateNotifier<ServerSettings> {
  final SharedPreferences _prefs;

  SettingsNotifier(this._prefs)
      : super(ServerSettings(
          serverUrl: _prefs.getString('server_ip') ?? defaultServerUrl,
          authToken: (_prefs.getString('auth_token') == null || _prefs.getString('auth_token') == 'gv_super_secret_token_12345')
              ? defaultAuthToken
              : _prefs.getString('auth_token')!,
        ));

  Future<void> updateSettings({required String serverUrl, required String authToken}) async {
    final cleanUrl = serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanToken = authToken.trim();

    await _prefs.setString('server_ip', cleanUrl);
    await _prefs.setString('auth_token', cleanToken);

    state = ServerSettings(
      serverUrl: cleanUrl,
      authToken: cleanToken,
    );
  }
}

final settingsNotifierProvider = StateNotifierProvider<SettingsNotifier, ServerSettings>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return SettingsNotifier(prefs);
});

final dioProvider = Provider<Dio>((ref) {
  final settings = ref.watch(settingsNotifierProvider);

  final dio = Dio(BaseOptions(
    baseUrl: settings.serverUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(minutes: 5),
    sendTimeout: const Duration(minutes: 15),
    headers: {
      'Accept': 'application/json',
    },
  ));

  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) {
      final token = settings.authToken.isNotEmpty ? settings.authToken : defaultAuthToken;
      options.headers['X-Auth-Token'] = token;
      return handler.next(options);
    },
  ));

  return dio;
});
