abstract final class ApiEndpoints {
  static const String health = '/health';
  static const String ready = '/ready';
  static const String authLogin = '/auth/login';
  static const String authMe = '/auth/me';
  static const String dashboardSummary = '/dashboard/summary';
  static const String projects = '/projects';

  static String projectById(String projectId) => '/projects/$projectId';
  static String projectTestSuites(String projectId) =>
      '/projects/$projectId/test-suites';
  static String testSuiteById(String suiteId) => '/test-suites/$suiteId';
  static String analyzeTestSuite(String suiteId) =>
      '/test-suites/$suiteId/analyze';
  static String generateScenarios(String suiteId) =>
      '/test-suites/$suiteId/generate-scenarios';
  static String testSuiteScenarios(String suiteId) =>
      '/test-suites/$suiteId/scenarios';
  static String approveTestSuite(String suiteId) =>
      '/test-suites/$suiteId/approve';
  static String executeTestSuite(String suiteId) =>
      '/test-suites/$suiteId/executions';
  static String testSuiteExecutions(String suiteId) =>
      '/test-suites/$suiteId/executions';
  static String executionById(String executionId) => '/executions/$executionId';
  static String executionReport(String executionId) =>
      '/executions/$executionId/report';
  static String executionAnalyses(String executionId) =>
      '/executions/$executionId/analyses';
  static String executionAnalysisById(String executionId, String analysisId) =>
      '/executions/$executionId/analyses/$analysisId';
  static String executionUsage(String executionId) =>
      '/billing/executions/$executionId/usage';
  static const String billingValidate = '/billing/validate';
  static const String billingInvoicePreview = '/billing/invoice-preview';
  static const String billingUsage = '/billing/usage';
  static const String billingInvoices = '/billing/invoices';
  static const String billingPayableInvoice = '/billing/invoices/payable';
  static String billingInvoiceById(String stripeInvoiceId) =>
      '/billing/invoices/$stripeInvoiceId';
}
