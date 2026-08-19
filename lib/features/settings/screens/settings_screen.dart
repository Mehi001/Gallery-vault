import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_endpoints.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import 'notification_settings_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late final TextEditingController _ipController;
  late final TextEditingController _tokenController;
  bool _isLoading = false;
  String _statusMessage = '';
  bool _isSuccess = false;
  bool _obscureToken = true;
  Map<String, dynamic>? _serverHealthData;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsNotifierProvider);
    _ipController = TextEditingController(text: settings.serverUrl);
    _tokenController = TextEditingController(text: settings.authToken);
  }

  String _cleanUrl(String rawUrl) {
    String url = rawUrl.trim().replaceAll(RegExp(r'/+$'), '');
    if (url.isNotEmpty && !url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'http://$url';
    }
    return url;
  }

  Future<void> _saveSettings() async {
    final cleanedUrl = _cleanUrl(_ipController.text);
    final cleanedToken = _tokenController.text.trim();

    _ipController.text = cleanedUrl;
    _tokenController.text = cleanedToken;

    await ref.read(settingsNotifierProvider.notifier).updateSettings(
          serverUrl: cleanedUrl,
          authToken: cleanedToken,
        );
  }

  Future<void> _testConnection() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _statusMessage = 'Server və təhlükəsizlik tokeni yoxlanılır...';
      _serverHealthData = null;
    });

    await _saveSettings();

    try {
      final dio = ref.read(dioProvider);

      // 1. Serverin canlı olub-olmaması yoxlanılır (/ping)
      final pingResponse = await dio.get(ApiEndpoints.ping);

      if (pingResponse.statusCode != 200) {
        if (mounted) {
          setState(() {
            _isSuccess = false;
            _statusMessage = '❌ Server cavab vermir (Status: ${pingResponse.statusCode})';
          });
        }
        return;
      }

      final version = pingResponse.data is Map ? pingResponse.data['version'] ?? '1.0.0' : '1.0.0';

      // 2. Auth Tokenin doğruluğu yoxlanılır (/verify-token)
      try {
        final authResponse = await dio.get(
          ApiEndpoints.verifyToken,
          options: Options(headers: {'X-Auth-Token': _tokenController.text.trim()}),
        );

        if (authResponse.statusCode == 200) {
          // Əlavə sistem statusunu da çəkək
          Map<String, dynamic>? healthData;
          try {
            final healthResp = await dio.get('/api/v1/health');
            if (healthResp.statusCode == 200 && healthResp.data is Map) {
              healthData = Map<String, dynamic>.from(healthResp.data);
            }
          } catch (_) {}

          if (mounted) {
            setState(() {
              _isSuccess = true;
              _serverHealthData = healthData;
              _statusMessage = '✅ Server aktivdir və Token təsdiqləndi! (v$version)';
            });
          }
        } else {
          if (mounted) {
            setState(() {
              _isSuccess = false;
              _statusMessage = '❌ Server aktivdir, lakin Token qəbul edilmədi (Status: ${authResponse.statusCode})';
            });
          }
        }
      } on DioException catch (authEx) {
        final code = authEx.response?.statusCode;
        if (mounted) {
          if (code == 401 || code == 403) {
            setState(() {
              _isSuccess = false;
              _statusMessage = '⚠️ Server işləyir, lakin X-Auth-Token YANLIŞDIR! (403 Forbidden)';
            });
          } else {
            setState(() {
              _isSuccess = true;
              _statusMessage = '✅ Server aktivdir (v$version)';
            });
          }
        }
      }
    } on DioException catch (e) {
      if (mounted) {
        String msg = '❌ Serverə qoşulmaq mümkün olmadı';
        if (e.type == DioExceptionType.connectionTimeout || e.type == DioExceptionType.receiveTimeout) {
          msg = '❌ Qoşulma vaxt aşımına uğradı (Timeout)';
        } else if (e.type == DioExceptionType.connectionError) {
          msg = '❌ Şəbəkə xətası: Server IP və ya Wi-Fi bağlantısını yoxlayın';
        } else if (e.message != null) {
          msg = '❌ Xəta: ${e.message}';
        }
        setState(() {
          _isSuccess = false;
          _statusMessage = msg;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSuccess = false;
          _statusMessage = '❌ Gözlənilməz xəta: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  void _resetToDefault() {
    setState(() {
      _ipController.text = defaultServerUrl;
      _tokenController.text = defaultAuthToken;
      _statusMessage = 'İlkin parametrlər bərpa edildi. Yadda saxlamaq üçün test edin.';
      _isSuccess = true;
      _serverHealthData = null;
    });
  }

  @override
  void dispose() {
    _ipController.dispose();
    _tokenController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) {
          await _saveSettings();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Server Sazlamaları'),
          centerTitle: true,
          actions: [
            IconButton(
              icon: const Icon(Icons.restore),
              tooltip: 'İlkin parametrlərə qaytar',
              onPressed: _resetToDefault,
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: AppSpacing.paddingL,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                elevation: 0,
                color: Theme.of(context).cardColor,
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadius.radiusL,
                  side: BorderSide(color: AppColors.borderLight12),
                ),
                child: Padding(
                  padding: AppSpacing.paddingM,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.storage_rounded, color: AppColors.accentBlue, size: 22),
                          SizedBox(width: 8),
                          Text(
                            'FastAPI Vault Serveri',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.s),
                      const Text(
                        'Ev şəbəkənizdəki FastAPI ehtiyat nüsxə serverinin IP ünvanını və təhlükəsizlik tokenini daxil edin.',
                        style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                      ),
                      const SizedBox(height: AppSpacing.l),
                      TextField(
                        controller: _ipController,
                        decoration: const InputDecoration(
                          labelText: 'Server URL',
                          hintText: 'http://192.168.1.100:7788',
                          prefixIcon: Icon(Icons.dns_outlined),
                          border: OutlineInputBorder(borderRadius: AppRadius.radiusM),
                          filled: true,
                        ),
                        keyboardType: TextInputType.url,
                      ),
                      const SizedBox(height: AppSpacing.m),
                      TextField(
                        controller: _tokenController,
                        obscureText: _obscureToken,
                        decoration: InputDecoration(
                          labelText: 'X-Auth-Token',
                          hintText: 'Gizli API token',
                          prefixIcon: const Icon(Icons.key_outlined),
                          suffixIcon: IconButton(
                            icon: Icon(_obscureToken ? Icons.visibility_off : Icons.visibility),
                            onPressed: () {
                              setState(() {
                                _obscureToken = !_obscureToken;
                              });
                            },
                          ),
                          border: const OutlineInputBorder(borderRadius: AppRadius.radiusM),
                          filled: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              Card(
                elevation: 0,
                color: Theme.of(context).cardColor,
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadius.radiusM,
                  side: BorderSide(color: AppColors.borderLight12),
                ),
                child: ListTile(
                  leading: const Icon(Icons.notifications_outlined, color: AppColors.accentBlue),
                  title: const Text('Bildiriş Sazlamaları'),
                  subtitle: const Text('Xatırlatmalar və yeni şəkil xəbərdarlıqları'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const NotificationSettingsScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              ElevatedButton.icon(
                onPressed: _isLoading ? null : _testConnection,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const RoundedRectangleBorder(borderRadius: AppRadius.radiusM),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: AppColors.textLight,
                ),
                icon: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textLight),
                      )
                    : const Icon(Icons.network_check),
                label: Text(
                  _isLoading ? 'Yoxlanılır...' : 'Yadda Saxla və Bağlantını Yoxla',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
              if (_statusMessage.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.m),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isSuccess
                        ? AppColors.success.withValues(alpha: 0.12)
                        : AppColors.danger.withValues(alpha: 0.12),
                    borderRadius: AppRadius.radiusM,
                    border: Border.all(color: _isSuccess ? AppColors.successDark : AppColors.dangerDark),
                  ),
                  child: Text(
                    _statusMessage,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _isSuccess ? AppColors.success : AppColors.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              if (_serverHealthData != null && _isSuccess) ...[
                const SizedBox(height: AppSpacing.m),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: AppRadius.radiusM,
                    border: Border.all(color: AppColors.borderLight24),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '📊 Server Sağlamlıq Göstəriciləri',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      const Divider(height: 16),
                      if (_serverHealthData!['system']?['disk'] != null)
                        Text(
                          '💾 Disk Sahəsi: ${_serverHealthData!['system']['disk']['free']} boş / ${_serverHealthData!['system']['disk']['total']} ümumi',
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      if (_serverHealthData!['vault_summary'] != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          '📁 Vault Arxivi: ${_serverHealthData!['vault_summary']['total_files']} fayl (${_serverHealthData!['vault_summary']['total_size']})',
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
