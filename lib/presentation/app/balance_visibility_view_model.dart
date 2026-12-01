import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lastro/domain/repositories/preferences_repository.dart';
import 'package:lastro/domain/use_cases/reveal_balance.dart';

class BalanceVisibilityState extends Equatable {
  const new({
    this.hidden = false,
    this.isAuthenticating = false,
    this.authFailed = false,
  });

  final bool hidden;
  final bool isAuthenticating;

  /// A última tentativa de exibir o saldo foi cancelada ou falhou.
  final bool authFailed;

  @override
  List<Object?> get props => [hidden, isAuthenticating, authFailed];
}

/// Ocultar/exibir o saldo, com a preferência mantida entre sessões.
class BalanceVisibilityViewModel extends Cubit<BalanceVisibilityState> {
  new({required this._preferences, required RevealBalance revealBalance})
    : _reveal = revealBalance,
      super(const BalanceVisibilityState(hidden: true));

  final PreferencesRepository _preferences;
  final RevealBalance _reveal;

  Future<void> load() async => emit(
    BalanceVisibilityState(hidden: await _preferences.isBalanceHidden()),
  );

  Future<void> hide() async {
    await _preferences.setBalanceHidden(true);
    emit(const BalanceVisibilityState(hidden: true));
  }

  Future<void> reveal({required String reason}) async {
    emit(const BalanceVisibilityState(hidden: true, isAuthenticating: true));
    final result = await _reveal(reason: reason);
    emit(
      result.isOk
          ? const BalanceVisibilityState()
          : const BalanceVisibilityState(hidden: true, authFailed: true),
    );
  }
}
