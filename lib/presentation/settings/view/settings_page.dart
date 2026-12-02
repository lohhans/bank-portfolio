import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/data/remote/fake_backend/chaos.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:lastro/presentation/settings/view_model/settings_state.dart';
import 'package:lastro/presentation/settings/view_model/settings_view_model.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatelessWidget {
  const new({super.key});

  static const _slow = ChaosConfig(
    minLatency: Duration(milliseconds: 1500),
    maxLatency: Duration(seconds: 3),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final vm = context.read<SettingsViewModel>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: BlocBuilder<SettingsViewModel, SettingsState>(
        builder: (context, state) {
          final chaos = state.chaos;
          final text = Theme.of(context).textTheme;
          Widget section(String title) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Semantics(
              header: true,
              child: Text(title, style: text.titleSmall),
            ),
          );
          return ListView(
            children: [
              section(l10n.themeSection),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SegmentedButton<AppThemePreference>(
                  segments: [
                    ButtonSegment(
                      value: AppThemePreference.system,
                      label: Text(l10n.themeSystem),
                    ),
                    ButtonSegment(
                      value: AppThemePreference.light,
                      label: Text(l10n.themeLight),
                    ),
                    ButtonSegment(
                      value: AppThemePreference.dark,
                      label: Text(l10n.themeDark),
                    ),
                  ],
                  selected: {state.theme},
                  onSelectionChanged: (s) => vm.setTheme(s.first),
                ),
              ),
              section(l10n.languageSection),
              RadioGroup<String?>(
                groupValue: state.localeCode,
                onChanged: vm.setLocale,
                child: Column(
                  children: [
                    RadioListTile<String?>(
                      value: null,
                      title: Text(l10n.languageSystem),
                    ),
                    RadioListTile<String?>(
                      value: 'pt',
                      title: Text(l10n.languagePt),
                    ),
                    RadioListTile<String?>(
                      value: 'en',
                      title: Text(l10n.languageEn),
                    ),
                  ],
                ),
              ),
              if (chaos != null) ...[
                section(l10n.chaosSection),
                ..._networkSwitches(context, chaos, vm.updateChaos),
                SwitchListTile(
                  title: Text(l10n.chaosMalformed),
                  value: chaos.malformedEvery > 0,
                  onChanged: (on) => vm.updateChaos(
                    chaos.copyWith(malformedEvery: on ? 10 : 0),
                  ),
                ),
              ],
              if (state.coinGeckoChaos case final coinGecko?) ...[
                section(l10n.chaosCoinGeckoSection),
                ..._networkSwitches(
                  context,
                  coinGecko,
                  vm.updateCoinGeckoChaos,
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  /// Latência, falhas 503, 429 e sem conexão: comuns às duas simulações.
  static List<Widget> _networkSwitches(
    BuildContext context,
    ChaosConfig chaos,
    void Function(ChaosConfig) update,
  ) {
    final l10n = context.l10n;
    return [
      SwitchListTile(
        title: Text(l10n.chaosSlow),
        value: chaos.minLatency >= _slow.minLatency,
        onChanged: (on) => update(
          chaos.copyWith(
            minLatency: on ? _slow.minLatency : const ChaosConfig().minLatency,
            maxLatency: on ? _slow.maxLatency : const ChaosConfig().maxLatency,
          ),
        ),
      ),
      SwitchListTile(
        title: Text(l10n.chaosErrors),
        value: chaos.errorRate > 0,
        onChanged: (on) => update(chaos.copyWith(errorRate: on ? 0.3 : 0)),
      ),
      SwitchListTile(
        title: Text(l10n.chaos429),
        value: chaos.force429,
        onChanged: (on) => update(chaos.copyWith(force429: on)),
      ),
      SwitchListTile(
        title: Text(l10n.chaosOffline),
        value: chaos.offline,
        onChanged: (on) => update(chaos.copyWith(offline: on)),
      ),
    ];
  }
}
