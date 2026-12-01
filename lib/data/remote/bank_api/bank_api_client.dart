import 'package:dio/dio.dart';
import 'package:lastro/data/remote/bank_api/dtos.dart';

/// Cliente da API bancária (simulada pelo `FakeBankBackend`).
class BankApiClient {
  new(this._dio);

  final Dio _dio;

  Future<AccountDto> fetchAccount({CancelToken? cancelToken}) async {
    final response = await _dio.get<Object?>(
      '/account',
      cancelToken: cancelToken,
    );
    return AccountDto.fromJson(response.data);
  }

  Future<TransactionPageDto> fetchTransactions({
    DateTime? updatedAfter,
    String? cursor,
    int limit = 100,
    CancelToken? cancelToken,
  }) async {
    final response = await _dio.get<Object?>(
      '/transactions',
      queryParameters: {
        'updated_after': ?updatedAfter?.toUtc().toIso8601String(),
        'cursor': ?cursor,
        'limit': limit,
      },
      cancelToken: cancelToken,
    );
    return TransactionPageDto.fromJson(response.data);
  }
}
