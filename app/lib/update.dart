import 'package:flutter/services.dart';

/// Repositório do GitHub onde as versões são publicadas (dono/nome).
/// Enquanto tiver "USUARIO", o app não procura atualizações.
const updateRepo = 'AlbertBidjeke/minha-programacao';

class UpdateInfo {
  final String version, notes, url;
  final int size;
  const UpdateInfo(this.version, this.notes, this.url, this.size);
  String get sizeMb => '${(size / 1048576).toStringAsFixed(0)} MB';
}

List<int> _parse(String v) =>
    v.replaceAll(RegExp(r'^[vV]'), '').split(RegExp(r'[.+-]')).take(3).map((p) => int.tryParse(p) ?? 0).toList();

bool isNewer(String remote, String local) {
  final a = _parse(remote), b = _parse(local);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0, y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

class Updater {
  final MethodChannel ch;
  String version = '';
  String abi = '';
  Updater(this.ch);

  bool get configured => !updateRepo.startsWith('USUARIO');

  Future<void> loadInfo() async {
    final m = await ch.invokeMapMethod<String, dynamic>('appInfo');
    version = m?['version'] ?? '';
    abi = m?['abi'] ?? '';
  }

  /// null = já está na versão mais nova. Lança erro se não conseguir verificar.
  Future<UpdateInfo?> check() async {
    if (!configured) return null;
    if (version.isEmpty) await loadInfo();
    final r = await ch.invokeMapMethod<String, dynamic>('checkUpdate', {'repo': updateRepo});
    if (r == null) return null;
    final tag = '${r['tag']}';
    if (!isNewer(tag, version)) return null;
    final assets = ((r['assets'] as List?) ?? []).cast<Map>().where((a) => '${a['name']}'.toLowerCase().endsWith('.apk')).toList();
    if (assets.isEmpty) return null;
    // escolhe o APK certo para o processador do celular
    final want = abi.startsWith('arm64') ? 'arm64' : abi.startsWith('armeabi') ? 'armv7' : abi.startsWith('x86_64') ? 'x86_64' : '';
    final pick = assets.where((a) => want.isNotEmpty && '${a['name']}'.toLowerCase().endsWith('-$want.apk')).firstOrNull
        ?? assets.where((a) => '${a['name']}'.toLowerCase().endsWith('-universal.apk')).firstOrNull;
    if (pick == null) throw UnsupportedError('Sem APK para $abi');
    return UpdateInfo(tag.replaceAll(RegExp(r'^[vV]'), ''), '${r['notes'] ?? ''}'.trim(), '${pick['url']}', (pick['size'] as num?)?.toInt() ?? 0);
  }

  Future<String> download(UpdateInfo u) async => (await ch.invokeMethod<String>('downloadUpdate', {'url': u.url}))!;

  /// "installing" ou "needPermission"
  Future<String> install(String path) async => await ch.invokeMethod<String>('installUpdate', {'path': path}) ?? 'needPermission';

  Future<void> openPermission() => ch.invokeMethod('openInstallPermission');
}
