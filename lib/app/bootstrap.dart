import 'package:lastro/app/boot_error_app.dart';
import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/app/dependencies.dart';
import 'package:lastro/app/lastro_app.dart';
import 'package:lastro/app/observability/sentry_setup.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

Future<void> bootstrap(AppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();
  await runWithObservability(config, () => _start(config));
}

Future<void> _start(AppConfig config) async {
  try {
    final dependencies = await AppDependencies.create(config);
    runApp(LastroApp(dependencies: dependencies));
  } on Object catch (error, stackTrace) {
    await Sentry.captureException(error, stackTrace: stackTrace);
    runApp(BootErrorApp(onRetry: () => _start(config)));
  }
}
