import 'package:flutter/services.dart';

class DeviceAdminService {
  DeviceAdminService();

  static const MethodChannel _channel = MethodChannel(
    'id.ac.unida.sleeply/device_admin',
  );

  Future<bool> isAdminActive({bool fallbackState = true}) async {
    try {
      final result = await _channel.invokeMethod<bool>('isAdminActive');
      return result ?? fallbackState;
    } on MissingPluginException {
      return fallbackState;
    } on PlatformException {
      return fallbackState;
    }
  }

  Future<bool> requestAdminPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'requestAdminPermission',
      );
      return result ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> removeAdminPermission() async {
    try {
      final result = await _channel.invokeMethod<bool>('removeAdminPermission');
      return result ?? true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }

  /// Memanggil DevicePolicyManager.lockNow() melalui native Android MethodChannel.
  Future<bool> lockNow() async {
    try {
      final result = await _channel.invokeMethod<bool>('lockNow');
      return result ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Menyalakan/mematikan penjaga layar Sleep Lock di Android (foreground service).
  Future<void> setSleepLockActive(bool active) async {
    try {
      await _channel.invokeMethod<void>('setSleepLockActive', {
        'active': active,
      });
    } on MissingPluginException {
      // Platform non-Android (web/desktop/iOS) tidak memerlukan penjaga native.
    } on PlatformException {
      // Jangan ganggu sesi tidur bila izin/OS menolak penjaga native.
    }
  }

  /// Memeriksa apakah izin "Tampil di atas aplikasi lain" sudah aktif.
  Future<bool> isOverlayPermissionGranted({bool fallbackState = true}) async {
    try {
      final result =
          await _channel.invokeMethod<bool>('isOverlayPermissionGranted');
      return result ?? fallbackState;
    } on MissingPluginException {
      return fallbackState;
    } on PlatformException {
      return fallbackState;
    }
  }

  /// Membuka pengaturan izin overlay Android dan menunggu hasilnya.
  Future<bool> requestOverlayPermission() async {
    try {
      final result =
          await _channel.invokeMethod<bool>('requestOverlayPermission');
      return result ?? false;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return false;
    }
  }
}
