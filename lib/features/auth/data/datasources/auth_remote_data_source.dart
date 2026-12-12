import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../models/auth_token_response_model.dart';
import '../models/login_request_model.dart';
import '../models/user_profile_model.dart';

abstract interface class AuthRemoteDataSource {
  Future<AuthTokenResponseModel> login(LoginRequestModel request);
  Future<UserProfileModel> getCurrentUser();
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  const AuthRemoteDataSourceImpl({required Dio dio}) : _dio = dio;

  final Dio _dio;

  @override
  Future<AuthTokenResponseModel> login(LoginRequestModel request) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authLogin,
      data: request.toJson(),
    );
    return AuthTokenResponseModel.fromJson(response.data!);
  }

  @override
  Future<UserProfileModel> getCurrentUser() async {
    final response = await _dio.get<Map<String, dynamic>>(ApiEndpoints.authMe);
    return UserProfileModel.fromJson(response.data!);
  }
}
