import 'package:material_ui/material_ui.dart';

/// Raiz do aplicativo. Ganha dependências, rotas e tema nas próximas fases.
class LastroApp extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'Lastro',
      home: Scaffold(body: Center(child: Text('Lastro'))),
    );
  }
}
