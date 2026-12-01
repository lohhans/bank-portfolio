import 'package:lastro/app/l10n/gen/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Esqueleto; a tela completa entra numa tarefa seguinte.
class TransactionDetailPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(AppLocalizations.of(context).appTitle)),
  );
}
