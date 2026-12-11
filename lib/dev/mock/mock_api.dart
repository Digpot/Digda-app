import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

/// dev 미리보기용 가짜 API. 등록된 경로는 고정 응답, 나머지는 로그를 남기고 빈 응답.
class MockApiInterceptor extends Interceptor {
  MockApiInterceptor(this.routes);

  /// 미리보기 화면 위에 띄울 디버그 로그(가짜 응답이 없는 요청, 오류).
  static final log = ValueNotifier<List<String>>(const []);

  static void note(String line) => log.value = [...log.value, line];

  /// (METHOD, 경로 정규식) → 응답 본문.
  final List<(String, RegExp, Object? Function(RequestOptions))> routes;

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final path = options.uri.path.replaceFirst(RegExp(r'^/api(/v\d+)?'), '');
    for (final (method, re, body) in routes) {
      if (method == options.method && re.hasMatch(path)) {
        handler.resolve(Response(requestOptions: options, statusCode: 200, data: body(options)));
        return;
      }
    }
    note('MISS ${options.method} $path ${options.queryParameters}');
    handler.resolve(Response(
      requestOptions: options,
      statusCode: 200,
      data: options.method == 'GET' ? <String, dynamic>{} : null,
    ));
  }
}
