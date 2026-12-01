import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/domain/entities/sync_status.dart';
import 'package:lastro/presentation/app/sync_status_view_model.dart';
import 'package:lastro/presentation/shared/app_keys.dart';
import 'package:lastro/presentation/shared/context_ext.dart';
import 'package:lastro/presentation/shared/view_status.dart';
import 'package:lastro/presentation/shared/widgets/error_view.dart';
import 'package:lastro/presentation/shared/widgets/skeleton_list.dart';
import 'package:lastro/presentation/shared/widgets/sync_banner.dart';
import 'package:lastro/presentation/statement/view/active_filter_chips.dart';
import 'package:lastro/presentation/statement/view/filter_sheet.dart';
import 'package:lastro/presentation/statement/view/statement_list.dart';
import 'package:lastro/presentation/statement/view_model/statement_state.dart';
import 'package:lastro/presentation/statement/view_model/statement_view_model.dart';
import 'package:material_ui/material_ui.dart';

class StatementPage extends StatefulWidget {
  const new({super.key});

  @override
  State<StatementPage> createState() => _StatementPageState();
}

class _StatementPageState extends State<StatementPage> {
  late final TextEditingController _search;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(
      text: context.read<StatementViewModel>().state.searchText,
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openFilters(StatementState state) async {
    final vm = context.read<StatementViewModel>();
    final chosen = await showFilterSheet(context, initial: state.filter);
    if (chosen != null) await vm.applyFilter(chosen);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final vm = context.read<StatementViewModel>();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.statementTitle)),
      body: BlocConsumer<StatementViewModel, StatementState>(
        listenWhen: (a, b) =>
            b.searchText != a.searchText && b.searchText != _search.text,
        listener: (context, state) => _search.text = state.searchText,
        builder: (context, state) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: AppKeys.searchField,
                      controller: _search,
                      onChanged: vm.onSearchChanged,
                      maxLength: 100,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: l10n.searchHint,
                        prefixIcon: const Icon(Icons.search),
                        counterText: '',
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    key: AppKeys.filterButton,
                    onPressed: () => _openFilters(state),
                    icon: const Icon(Icons.tune),
                    label: Text(
                      state.filter.activeCount == 0
                          ? l10n.filters
                          : l10n.filtersCount(state.filter.activeCount),
                    ),
                  ),
                ],
              ),
            ),
            ActiveFilterChips(filter: state.filter, onChanged: vm.applyFilter),
            BlocBuilder<SyncStatusViewModel, SyncStatus>(
              builder: (context, sync) => SyncBanner(
                status: sync,
                onRetry: context.read<SyncStatusViewModel>().retry,
              ),
            ),
            Expanded(
              child: switch (state.status) {
                ViewStatus.initial ||
                ViewStatus.loading => const SkeletonList(),
                ViewStatus.failure => ErrorView(
                  failure: state.failure!,
                  onRetry: vm.retry,
                ),
                ViewStatus.ready => StatementList(state: state),
              },
            ),
          ],
        ),
      ),
    );
  }
}
