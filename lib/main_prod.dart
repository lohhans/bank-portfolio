import 'package:lastro/app/bootstrap.dart';
import 'package:lastro/app/config/app_config.dart';

Future<void> main() => bootstrap(AppConfig.fromEnvironment(Flavor.prod));
