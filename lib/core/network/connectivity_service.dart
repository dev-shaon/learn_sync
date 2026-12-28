import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reports whether the device has a network connection. A connected network
/// may still have no internet, so API calls must handle failures as well.
class ConnectivityService {
  const ConnectivityService(this._connectivity);

  final Connectivity _connectivity;

  Stream<bool> watch() => _statuses().distinct();

  Stream<bool> _statuses() async* {
    yield _isConnected(await _connectivity.checkConnectivity());
    yield* _connectivity.onConnectivityChanged.map(_isConnected);
  }

  bool _isConnected(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);
}

final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => ConnectivityService(Connectivity()),
);

final isConnectedProvider = StreamProvider<bool>(
  (ref) => ref.watch(connectivityServiceProvider).watch(),
);
