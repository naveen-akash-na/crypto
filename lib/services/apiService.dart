import 'package:dio/dio.dart';
import 'package:get/get.dart' hide Response;

import '../constants/apiConstants.dart';
import '../utils/appStrings.dart';

class ApiService {
  ApiService()
    : dio = Dio(
        BaseOptions(
          baseUrl: ApiConstants.baseUrl,
          connectTimeout: ApiConstants.connectTimeout,
          receiveTimeout: ApiConstants.receiveTimeout,
          headers: {'Accept': 'application/json'},
        ),
      );

  final Dio dio;
  final coinPaprikaUsed = false.obs;
  CancelToken? _activeChartRequest;

  void _recordProvider(Response<dynamic> response) {
    if (response.headers.value('x-market-data-provider') == 'coinpaprika') {
      coinPaprikaUsed.value = true;
    }
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await dio.get<dynamic>(path, queryParameters: query);
      _recordProvider(response);
      final body = response.data;
      if (body is Map && body['error'] != null) {
        throw Exception('${body['error']}');
      }
      return body is Map && body.containsKey('data') ? body['data'] : body;
    } on DioException catch (error) {
      final code = error.response?.statusCode;
      if (code == 429) {
        throw Exception(AppStrings.text('api.rateLimit'));
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw Exception(AppStrings.text('api.marketTimeout'));
      }
      throw Exception(
        error.response?.data is Map
            ? '${error.response?.data['error'] ?? AppStrings.text('api.marketUnavailable')}'
            : AppStrings.text('api.backendUnavailable'),
      );
    }
  }

  Future<dynamic> chart(String id, int days) async {
    return _chartRequest('/chart', id, days);
  }

  Future<dynamic> ohlc(String id, int days, {String? interval, String? symbol}) {
    return _chartRequest('/ohlc', id, days, interval: interval, symbol: symbol);
  }

  Future<dynamic> _chartRequest(String route, String id, int days, {String? interval, String? symbol}) async {
    _activeChartRequest?.cancel('Chart range changed');
    final token = CancelToken();
    _activeChartRequest = token;
    final queryParameters = <String, dynamic>{'days': days};
    if (interval != null) queryParameters['interval'] = interval;
    if (symbol != null) queryParameters['symbol'] = symbol;
    try {
      final response = await dio.get<dynamic>(
        '/api/coins/$id$route',
        queryParameters: queryParameters,
        cancelToken: token,
      );
      _recordProvider(response);
      final body = response.data;
      if (body is Map && body['error'] != null) {
        throw Exception('${body['error']}');
      }
      return body is Map && body.containsKey('data') ? body['data'] : body;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) rethrow;
      if (error.response?.statusCode == 429) {
        throw Exception(AppStrings.text('api.rateLimit'));
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        throw Exception(AppStrings.text('api.chartTimeout'));
      }
      throw Exception(AppStrings.text('api.chartUnavailable'));
    }
  }

  void cancelChart() {
    _activeChartRequest?.cancel('Chart screen closed');
    _activeChartRequest = null;
  }
}
