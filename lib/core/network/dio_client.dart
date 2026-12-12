import 'package:dio/dio.dart';

import '../config/app_config.dart';
import 'auth_interceptor.dart';

class DioClient {
  DioClient({
    required AppConfig config,
    required AuthInterceptor authInterceptor,
  }) : dio = Dio(
         BaseOptions(
           baseUrl: config.apiBaseUrl,
           connectTimeout: config.connectTimeout,
           receiveTimeout: config.receiveTimeout,
           sendTimeout: config.sendTimeout,
           contentType: Headers.jsonContentType,
           responseType: ResponseType.json,
           headers: const {'Accept': 'application/json'},
         ),
       )..interceptors.add(authInterceptor);

  final Dio dio;
}
