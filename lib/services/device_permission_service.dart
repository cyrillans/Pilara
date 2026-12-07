import 'package:permission_handler/permission_handler.dart';

enum DevicePermission {
  camera,
  location,
  notifications,
}

abstract interface class DevicePermissionService {
  Future<Map<DevicePermission, bool>> checkStatuses();
  Future<bool> openSettings();
}

class PermissionHandlerDevicePermissionService
    implements DevicePermissionService {
  PermissionHandlerDevicePermissionService._();

  static final instance = PermissionHandlerDevicePermissionService._();

  @override
  Future<Map<DevicePermission, bool>> checkStatuses() async {
    final statuses = await Future.wait([
      Permission.camera.status,
      Permission.location.status,
      Permission.notification.status,
    ]);

    return {
      DevicePermission.camera: statuses[0].isGranted,
      DevicePermission.location: statuses[1].isGranted,
      DevicePermission.notifications: statuses[2].isGranted,
    };
  }

  @override
  Future<bool> openSettings() => openAppSettings();
}
