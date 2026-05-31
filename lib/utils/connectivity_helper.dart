import 'package:connectivity_plus/connectivity_plus.dart';

/// Helper for checking network connectivity status.
class ConnectivityHelper {
  ConnectivityHelper._();

  static final Connectivity _connectivity = Connectivity();

  /// Returns true if the device has an active internet connection.
  static Future<bool> isConnected() async {
    final results = await _connectivity.checkConnectivity();
    return results.isNotEmpty &&
        results.any((r) => r != ConnectivityResult.none);
  }

  /// Stream of connectivity changes — useful for reactive UI updates.
  static Stream<bool> get onConnectivityChanged =>
      _connectivity.onConnectivityChanged.map(
        (results) =>
            results.isNotEmpty &&
            results.any((r) => r != ConnectivityResult.none),
      );
}
