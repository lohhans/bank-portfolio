import 'package:lastro/app/config/app_config.dart';
import 'package:lastro/app/dependencies.dart';
import 'package:lastro/app/lastro_app.dart';
import 'package:lastro/app/observability/sentry_setup.dart';
import 'package:material_ui/material_ui.dart';

Future<void> bootstrap(AppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();
  await runWithObservability(config, () async {
    final dependencies = await AppDependencies.create(config);
    runApp(LastroApp(dependencies: dependencies));
  });
}
