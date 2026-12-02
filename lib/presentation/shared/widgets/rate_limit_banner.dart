import 'dart:async';

import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Aviso de limite de requisições da CoinGecko com contagem regressiva.
/// Chama [onExpired] uma vez quando a espera termina (nova tentativa).
class RateLimitBanner extends StatefulWidget {
  const new({required this.untilUtc, required this.onExpired, super.key});

  final DateTime untilUtc;
  final VoidCallback onExpired;

  @override
  State<RateLimitBanner> createState() => _RateLimitBannerState();
}

class _RateLimitBannerState extends State<RateLimitBanner> {
  Timer? _ticker;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  @override
  void didUpdateWidget(RateLimitBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.untilUtc != widget.untilUtc) _fired = false;
  }

  void _tick() {
    if (!mounted) return;
    if (_remainingSeconds() <= 0 && !_fired) {
      _fired = true;
      widget.onExpired();
    }
    setState(() {});
  }

  int _remainingSeconds() {
    final ms = widget.untilUtc
        .difference(context.clock.nowUtc())
        .inMilliseconds;
    return ms <= 0 ? 0 : (ms + 999) ~/ 1000;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seconds = _remainingSeconds();
    if (seconds <= 0) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Material(
        color: scheme.tertiaryContainer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Icon(Icons.hourglass_top, color: scheme.onTertiaryContainer),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.l10n.rateLimitBanner(seconds),
                  style: TextStyle(color: scheme.onTertiaryContainer),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
