import 'package:equatable/equatable.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/domain/entities/transaction.dart';
import 'package:lastro/domain/services/statement_grouping.dart';
import 'package:lastro/domain/transaction_filter.dart';
import 'package:lastro/presentation/shared/view_status.dart';

const _keep = Object();

class StatementState extends Equatable {
  const new({
    this.status = ViewStatus.initial,
    this.filter = const TransactionFilter(),
    this.searchText = '',
    this.items = const [],
    this.groups = const [],
    this.next,
    this.isLoadingMore = false,
    this.loadMoreFailure,
    this.failure,
    this.isRefreshing = false,
  });

  final ViewStatus status;
  final TransactionFilter filter;

  /// Texto como digitado (o filtro recebe a versão sanitizada após o debounce).
  final String searchText;
  final List<Transaction> items;
  final List<DayGroup> groups;
  final TransactionCursor? next;
  final bool isLoadingMore;
  final Failure? loadMoreFailure;
  final Failure? failure;
  final bool isRefreshing;

  bool get hasMore => next != null;

  StatementState copyWith({
    ViewStatus? status,
    TransactionFilter? filter,
    String? searchText,
    List<Transaction>? items,
    List<DayGroup>? groups,
    Object? next = _keep,
    bool? isLoadingMore,
    Object? loadMoreFailure = _keep,
    Object? failure = _keep,
    bool? isRefreshing,
  }) => StatementState(
    status: status ?? this.status,
    filter: filter ?? this.filter,
    searchText: searchText ?? this.searchText,
    items: items ?? this.items,
    groups: groups ?? this.groups,
    next: identical(next, _keep) ? this.next : next as TransactionCursor?,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    loadMoreFailure: identical(loadMoreFailure, _keep)
        ? this.loadMoreFailure
        : loadMoreFailure as Failure?,
    failure: identical(failure, _keep) ? this.failure : failure as Failure?,
    isRefreshing: isRefreshing ?? this.isRefreshing,
  );

  @override
  List<Object?> get props => [
    status,
    filter,
    searchText,
    items,
    groups,
    next,
    isLoadingMore,
    loadMoreFailure,
    failure,
    isRefreshing,
  ];
}
