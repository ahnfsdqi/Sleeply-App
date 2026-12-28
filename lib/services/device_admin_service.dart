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
}
