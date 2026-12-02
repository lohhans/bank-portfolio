import 'dart:async';

import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

/// Aviso de limite de requisições da CoinGecko com contagem regressiva.
///
/// Ao fim da primeira espera chama [onExpired] (nova tentativa automática).
/// Se o limite continuar, não tenta sozinho de novo: mostra "Tentar agora",
/// para não gastar chamadas em ciclo enquanto a tela fica aberta. O leitor
/// de tela recebe uma mensagem fixa, sem a contagem a cada segundo.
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
  bool _autoRetried = false;
  bool _needsManual = false;

  @override
  void initState() {
    super.initState();
    _startTicker();
  }

  @override
  void didUpdateWidget(RateLimitBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.untilUtc != widget.untilUtc) {
      _fired = false;
      _needsManual = false;
      _startTicker();
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    if (_remainingSeconds() <= 0 && !_fired) {
      _fired = true;
      _ticker?.cancel();
      if (_autoRetried) {
        _needsManual = true;
      } else {
        _autoRetried = true;
        widget.onExpired();
      }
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
    final l10n = context.l10n;
    final seconds = _remainingSeconds();
    if (seconds <= 0 && !_needsManual) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final style = TextStyle(color: scheme.onTertiaryContainer);
    return Material(
      color: scheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        child: Row(
          children: [
            Icon(Icons.hourglass_top, color: scheme.onTertiaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: _needsManual
                    ? Semantics(
                        liveRegion: true,
                        child: Text(l10n.rateLimitStill, style: style),
                      )
                    : Semantics(
                        liveRegion: true,
                        label: l10n.rateLimitSemantics,
                        excludeSemantics: true,
                        child: Text(
                          l10n.rateLimitBanner(seconds),
                          style: style,
                        ),
                      ),
              ),
            ),
            if (_needsManual)
              TextButton(
                onPressed: widget.onExpired,
                child: Text(l10n.retryNow),
              ),
          ],
        ),
      ),
    );
  }
}
