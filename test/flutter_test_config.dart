import 'dart:async';

import 'package:alchemist/alchemist.dart';

/// Goldens só no modo CI do alchemist (texto em blocos), para o resultado
/// ser idêntico em qualquer máquina.
Future<void> testExecutable(FutureOr<void> Function() testMain) =>
    AlchemistConfig.runWithConfig(
      config: const AlchemistConfig(
        platformGoldensConfig: PlatformGoldensConfig(enabled: false),
      ),
      run: () async {
        await testMain();
      },
    );
