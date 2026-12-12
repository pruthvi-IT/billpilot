import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../../features/auth/data/datasources/auth_remote_data_source.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/billing/data/datasources/billing_remote_datasource.dart';
import '../../features/billing/data/repositories/billing_repository_impl.dart';
import '../../features/billing/domain/repositories/billing_repository.dart';
import '../../features/billing/presentation/cubit/billing_cubit.dart';
import '../../features/billing/presentation/cubit/invoice_details_cubit.dart';
import '../../features/dashboard/data/datasources/dashboard_remote_data_source.dart';
import '../../features/dashboard/data/repositories/dashboard_repository_impl.dart';
import '../../features/dashboard/domain/repositories/dashboard_repository.dart';
import '../../features/dashboard/presentation/cubit/dashboard_cubit.dart';
import '../../features/projects/data/datasources/projects_remote_data_source.dart';
import '../../features/projects/data/repositories/projects_repository_impl.dart';
import '../../features/projects/domain/repositories/projects_repository.dart';
import '../../features/projects/presentation/cubit/project_details_cubit.dart';
import '../../features/projects/presentation/cubit/project_form_cubit.dart';
import '../../features/projects/presentation/cubit/projects_cubit.dart';
import '../../features/reports/data/datasources/reports_remote_datasource.dart';
import '../../features/reports/data/repositories/reports_repository_impl.dart';
import '../../features/reports/domain/repositories/reports_repository.dart';
import '../../features/reports/presentation/cubit/financial_report_cubit.dart';
import '../../features/reports/presentation/cubit/reports_cubit.dart';
import '../../features/reports/presentation/cubit/root_cause_analysis_cubit.dart';
import '../../features/simulations/data/datasources/execution_remote_datasource.dart';
import '../../features/simulations/data/datasources/simulation_remote_datasource.dart';
import '../../features/simulations/data/repositories/execution_repository_impl.dart';
import '../../features/simulations/data/repositories/simulation_repository_impl.dart';
import '../../features/simulations/domain/repositories/execution_repository.dart';
import '../../features/simulations/domain/repositories/simulation_repository.dart';
import '../../features/simulations/presentation/cubit/execution_cubit.dart';
import '../../features/simulations/presentation/cubit/execution_history_cubit.dart';
import '../../features/simulations/presentation/cubit/simulations_cubit.dart';
import '../../features/simulations/presentation/cubit/test_suite_workflow_cubit.dart';
import '../config/app_config.dart';
import '../network/auth_interceptor.dart';
import '../network/auth_session_manager.dart';
import '../network/dio_client.dart';
import '../theme/theme_cubit.dart';
import '../utils/external_url_launcher.dart';

final GetIt getIt = GetIt.instance;

Future<void> configureDependencies({AppConfig? configOverride}) async {
  await getIt.reset();

  final config = configOverride ?? AppConfig.fromEnvironment();
  getIt.registerSingleton<AppConfig>(config);

  final sessionManager = AuthSessionManager();
  getIt.registerSingleton<AuthSessionManager>(sessionManager);

  final authInterceptor = AuthInterceptor(
    sessionManager: sessionManager,
    apiBaseUrl: config.apiBaseUrl,
  );
  getIt.registerSingleton<AuthInterceptor>(authInterceptor);

  final dioClient = DioClient(config: config, authInterceptor: authInterceptor);
  getIt.registerSingleton<DioClient>(dioClient);
  getIt.registerSingleton<Dio>(dioClient.dio);

  getIt.registerLazySingleton<AuthRemoteDataSource>(
    () => AuthRemoteDataSourceImpl(dio: getIt<Dio>()),
  );

  getIt.registerLazySingleton<AuthRepository>(
    () => AuthRepositoryImpl(
      remoteDataSource: getIt<AuthRemoteDataSource>(),
      sessionManager: getIt<AuthSessionManager>(),
    ),
  );

  final authCubit = AuthCubit(authRepository: getIt<AuthRepository>());
  authInterceptor.onSessionExpired = authCubit.markSessionExpired;
  getIt.registerSingleton<AuthCubit>(authCubit);

  getIt.registerLazySingleton<DashboardRemoteDataSource>(
    () => DashboardRemoteDataSourceImpl(dio: getIt<Dio>()),
  );
  getIt.registerLazySingleton<DashboardRepository>(
    () => DashboardRepositoryImpl(
      remoteDataSource: getIt<DashboardRemoteDataSource>(),
    ),
  );
  getIt.registerFactory<DashboardCubit>(
    () => DashboardCubit(dashboardRepository: getIt<DashboardRepository>()),
  );

  getIt.registerLazySingleton<ProjectsRemoteDataSource>(
    () => ProjectsRemoteDataSourceImpl(dio: getIt<Dio>()),
  );
  getIt.registerLazySingleton<ProjectsRepository>(
    () => ProjectsRepositoryImpl(
      remoteDataSource: getIt<ProjectsRemoteDataSource>(),
    ),
  );
  getIt.registerFactory<ProjectsCubit>(
    () => ProjectsCubit(projectsRepository: getIt<ProjectsRepository>()),
  );
  getIt.registerFactory<ProjectDetailsCubit>(
    () => ProjectDetailsCubit(projectsRepository: getIt<ProjectsRepository>()),
  );
  getIt.registerFactory<ProjectFormCubit>(
    () => ProjectFormCubit(projectsRepository: getIt<ProjectsRepository>()),
  );

  getIt.registerLazySingleton<SimulationRemoteDataSource>(
    () => SimulationRemoteDataSourceImpl(dio: getIt<Dio>()),
  );
  getIt.registerLazySingleton<SimulationRepository>(
    () => SimulationRepositoryImpl(
      remoteDataSource: getIt<SimulationRemoteDataSource>(),
    ),
  );
  getIt.registerFactory<SimulationsCubit>(
    () => SimulationsCubit(
      projectsRepository: getIt<ProjectsRepository>(),
      simulationRepository: getIt<SimulationRepository>(),
    ),
  );
  getIt.registerFactory<TestSuiteWorkflowCubit>(
    () => TestSuiteWorkflowCubit(
      projectsRepository: getIt<ProjectsRepository>(),
      simulationRepository: getIt<SimulationRepository>(),
    ),
  );

  getIt.registerLazySingleton<ExecutionRemoteDataSource>(
    () => ExecutionRemoteDataSourceImpl(dio: getIt<Dio>()),
  );
  getIt.registerLazySingleton<ExecutionRepository>(
    () => ExecutionRepositoryImpl(
      remoteDataSource: getIt<ExecutionRemoteDataSource>(),
    ),
  );
  getIt.registerFactory<ExecutionCubit>(
    () => ExecutionCubit(executionRepository: getIt<ExecutionRepository>()),
  );
  getIt.registerFactory<ExecutionHistoryCubit>(
    () => ExecutionHistoryCubit(
      simulationRepository: getIt<SimulationRepository>(),
      executionRepository: getIt<ExecutionRepository>(),
    ),
  );

  getIt.registerLazySingleton<ReportsRemoteDataSource>(
    () => ReportsRemoteDataSourceImpl(dio: getIt<Dio>()),
  );
  getIt.registerLazySingleton<ReportsRepository>(
    () => ReportsRepositoryImpl(
      remoteDataSource: getIt<ReportsRemoteDataSource>(),
    ),
  );
  getIt.registerFactory<FinancialReportCubit>(
    () => FinancialReportCubit(
      reportsRepository: getIt<ReportsRepository>(),
      executionRepository: getIt<ExecutionRepository>(),
      simulationRepository: getIt<SimulationRepository>(),
    ),
  );
  getIt.registerFactory<RootCauseAnalysisCubit>(
    () => RootCauseAnalysisCubit(reportsRepository: getIt<ReportsRepository>()),
  );
  getIt.registerFactory<ReportsCubit>(
    () => ReportsCubit(
      projectsRepository: getIt<ProjectsRepository>(),
      simulationRepository: getIt<SimulationRepository>(),
      executionRepository: getIt<ExecutionRepository>(),
      reportsRepository: getIt<ReportsRepository>(),
    ),
  );

  getIt.registerLazySingleton<ExternalUrlLauncher>(
    () => const BrowserExternalUrlLauncher(),
  );
  getIt.registerLazySingleton<BillingRemoteDataSource>(
    () => BillingRemoteDataSourceImpl(dio: getIt<Dio>()),
  );
  getIt.registerLazySingleton<BillingRepository>(
    () => BillingRepositoryImpl(
      remoteDataSource: getIt<BillingRemoteDataSource>(),
    ),
  );
  getIt.registerFactory<BillingCubit>(
    () => BillingCubit(billingRepository: getIt<BillingRepository>()),
  );
  getIt.registerSingleton<ThemeCubit>(ThemeCubit());

  getIt.registerFactory<InvoiceDetailsCubit>(
    () => InvoiceDetailsCubit(billingRepository: getIt<BillingRepository>()),
  );
}
