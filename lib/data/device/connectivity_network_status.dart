import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:lastro/domain/services/network_status.dart';

/// Conectividade via `connectivity_plus`: sem nenhuma interface de rede
/// (modo avião, Wi-Fi e dados desligados) o aparelho está offline.
class ConnectivityNetworkStatus implements NetworkStatus {
  new([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  static bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  @override
  Future<bool> isOnline() async =>
      _online(await _connectivity.checkConnectivity());

  @override
  Stream<bool> get onChange =>
      _connectivity.onConnectivityChanged.map(_online).distinct();
}
