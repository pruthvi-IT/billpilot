import 'package:dio/dio.dart';

import '../../../../core/constants/api_endpoints.dart';
import '../models/dashboard_summary_model.dart';

abstract interface class DashboardRemoteDataSource {
  Future<DashboardSummaryModel> getDashboardSummary();
}

class DashboardRemoteDataSourceImpl implements DashboardRemoteDataSource {
  DashboardRemoteDataSourceImpl({required Dio dio}) : _dio = dio;

  final Dio _dio;

  @override
  Future<DashboardSummaryModel> getDashboardSummary() async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.dashboardSummary,
    );
    return DashboardSummaryModel.fromJson(response.data!);
  }
}
