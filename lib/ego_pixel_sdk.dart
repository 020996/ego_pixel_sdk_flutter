/// Dart/Flutter port of the external-tracking SDK. Wire-compatible with the
/// React Native SDK.
library;

export 'src/client.dart';
export 'src/device.dart' show DeviceProbe, readDevice;
export 'src/payload.dart'
    show buildBody, numericId, localWallClockMs, shouldSend, hashedCustomer, EventInput, Context;
export 'src/sha256.dart' show sha256Hex;
export 'src/types.dart';
