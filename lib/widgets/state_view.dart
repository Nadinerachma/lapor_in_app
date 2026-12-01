
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/ui_state.dart';
import '../providers/ui_state_provider.dart';

class StateView<T> extends StatelessWidget {
  final Widget Function(T data) onData;
  final Widget Function()? onEmpty;
  final VoidCallback? onRetry;

  const StateView({
    super.key,
    required this.onData,
    this.onEmpty,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<UiStateProvider<T>>(
      builder: (context, provider, child) {
        final state = provider.state;

        switch (state.status) {
          case UiStatus.loading:
            return const Center(
              child: CircularProgressIndicator(),
            );

          case UiStatus.data:
            return onData(state.data as T);

          case UiStatus.empty:
            return onEmpty?.call() ??
                const Center(
                  child: Text('Belum ada data tersedia'),
                );

          case UiStatus.error:
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 42,
                      color: Colors.redAccent,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      state.message ?? 'Terjadi kesalahan',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    if (onRetry != null)
                      ElevatedButton(
                        onPressed: onRetry,
                        child: const Text('Coba Lagi'),
                      ),
                  ],
                ),
              ),
            );
        }
      },
    );
  }
}
