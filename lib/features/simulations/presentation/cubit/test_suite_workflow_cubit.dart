import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../projects/domain/repositories/projects_repository.dart';
import '../../domain/entities/billing_configuration.dart';
import '../../domain/repositories/simulation_repository.dart';
import 'test_suite_workflow_state.dart';

class TestSuiteWorkflowCubit extends Cubit<TestSuiteWorkflowState> {
  TestSuiteWorkflowCubit({
    required ProjectsRepository projectsRepository,
    required SimulationRepository simulationRepository,
  }) : _projectsRepository = projectsRepository,
       _simulationRepository = simulationRepository,
       super(const TestSuiteWorkflowState());

  final ProjectsRepository _projectsRepository;
  final SimulationRepository _simulationRepository;

  Future<void> initializeNew({String? initialProjectId}) async {
    emit(
      state.copyWith(
        isInitializing: true,
        clearLoadError: true,
        clearActionError: true,
        clearInfoMessage: true,
      ),
    );

    final projectsResult = await _projectsRepository.listProjects(
      limit: 100,
      offset: 0,
    );
    if (projectsResult.failure != null) {
      emit(
        state.copyWith(
          isInitializing: false,
          loadError: projectsResult.failure!.message,
        ),
      );
      return;
    }

    final projects = projectsResult.data!.items;
    String? resolvedProjectId;
    if (initialProjectId != null &&
        projects.any((p) => p.id == initialProjectId)) {
      resolvedProjectId = initialProjectId;
    } else if (projects.length == 1) {
      resolvedProjectId = projects.first.id;
    }

    emit(
      state.copyWith(
        isInitializing: false,
        projects: projects,
        selectedProjectId: resolvedProjectId,
        hasUnsavedChanges: false,
      ),
    );
  }

  Future<void> initializeExisting(String suiteId) async {
    emit(
      state.copyWith(
        isInitializing: true,
        clearLoadError: true,
        clearActionError: true,
        clearInfoMessage: true,
      ),
    );

    final projectsFuture = _projectsRepository.listProjects(
      limit: 100,
      offset: 0,
    );
    final suiteFuture = _simulationRepository.getTestSuite(suiteId);
    final scenariosFuture = _simulationRepository.listScenarios(suiteId);

    final projectsResult = await projectsFuture;
    final suiteResult = await suiteFuture;
    final scenariosResult = await scenariosFuture;

    if (suiteResult.failure != null) {
      emit(
        state.copyWith(
          isInitializing: false,
          loadError: suiteResult.failure!.message,
        ),
      );
      return;
    }

    final suite = suiteResult.suite!;
    final scenarios = scenariosResult.scenarios ?? const [];
    final initialStep = (scenarios.isNotEmpty || suite.isApproved)
        ? 3
        : (suite.extractedAnalysis != null ||
              suite.status == 'needs_clarification' ||
              suite.status == 'ready_for_review')
        ? 2
        : 0;

    emit(
      state.copyWith(
        isInitializing: false,
        projects: projectsResult.data?.items ?? const [],
        selectedProjectId: suite.projectId,
        name: suite.name,
        billingPolicy: suite.billingPolicy,
        proposedConfiguration: suite.proposedConfiguration,
        suite: suite,
        scenarios: scenarios,
        currentStep: initialStep,
        hasUnsavedChanges: false,
      ),
    );
  }

  void goToStep(int step) {
    if (step < 0 || step > 3) {
      return;
    }
    emit(
      state.copyWith(
        currentStep: step,
        clearActionError: true,
        clearInfoMessage: true,
      ),
    );
  }

  void updateDraft({
    String? projectId,
    String? name,
    String? billingPolicy,
    BillingConfiguration? proposedConfiguration,
  }) {
    emit(
      state.copyWith(
        selectedProjectId: projectId ?? state.selectedProjectId,
        name: name ?? state.name,
        billingPolicy: billingPolicy ?? state.billingPolicy,
        proposedConfiguration:
            proposedConfiguration ?? state.proposedConfiguration,
        hasUnsavedChanges: true,
        clearActionError: true,
        clearInfoMessage: true,
      ),
    );
  }

  Future<bool> saveDraft({bool advanceToNextStep = false}) async {
    if (state.isBusy) {
      return false;
    }

    final projectId = state.selectedProjectId;
    final trimmedName = state.name.trim();
    final trimmedPolicy = state.billingPolicy.trim();

    if (projectId == null || projectId.isEmpty) {
      emit(state.copyWith(actionError: 'Please select a project first.'));
      return false;
    }
    if (trimmedName.isEmpty) {
      emit(state.copyWith(actionError: 'Test suite name is required.'));
      return false;
    }
    if (trimmedPolicy.isEmpty) {
      emit(state.copyWith(actionError: 'Billing policy is required.'));
      return false;
    }

    emit(
      state.copyWith(
        isSaving: true,
        clearActionError: true,
        clearInfoMessage: true,
      ),
    );

    final existing = state.suite;
    final result = existing == null
        ? await _simulationRepository.createTestSuite(
            projectId: projectId,
            name: trimmedName,
            billingPolicy: trimmedPolicy,
            proposedConfiguration: state.proposedConfiguration,
          )
        : await _simulationRepository.updateTestSuite(
            suiteId: existing.id,
            name: trimmedName,
            billingPolicy: trimmedPolicy,
            proposedConfiguration: state.proposedConfiguration,
          );

    if (result.failure != null) {
      emit(
        state.copyWith(isSaving: false, actionError: result.failure!.message),
      );
      return false;
    }

    final saved = result.suite!;
    emit(
      state.copyWith(
        isSaving: false,
        suite: saved,
        name: saved.name,
        billingPolicy: saved.billingPolicy,
        proposedConfiguration: saved.proposedConfiguration,
        hasUnsavedChanges: false,
        currentStep: advanceToNextStep
            ? (state.currentStep + 1).clamp(0, 3)
            : state.currentStep,
        infoMessage: existing == null
            ? 'Draft test suite saved.'
            : 'Test suite draft updated.',
      ),
    );
    return true;
  }

  Future<void> analyzePolicy() async {
    if (state.isBusy) {
      return;
    }

    if (state.suite == null || (state.hasUnsavedChanges && state.isEditable)) {
      final savedOk = await saveDraft();
      if (!savedOk) {
        return;
      }
    }

    final suite = state.suite!;
    emit(
      state.copyWith(
        isAnalyzing: true,
        currentStep: 2,
        clearActionError: true,
        clearInfoMessage: true,
      ),
    );

    final analysisCall = await _simulationRepository.analyzeTestSuite(suite.id);
    final refreshedSuite = await _simulationRepository.getTestSuite(suite.id);

    if (analysisCall.failure != null) {
      emit(
        state.copyWith(
          isAnalyzing: false,
          suite: refreshedSuite.suite ?? suite,
          actionError: analysisCall.failure!.message,
        ),
      );
      return;
    }

    final latest = refreshedSuite.suite ?? suite;
    final statusMsg = latest.status == 'ready_for_review'
        ? 'Billing policy analyzed successfully. Review extracted rules before generating scenarios.'
        : 'Analysis identified missing or unsupported requirements. Please review and update your billing policy.';

    emit(
      state.copyWith(isAnalyzing: false, suite: latest, infoMessage: statusMsg),
    );
  }

  Future<void> generateScenarios() async {
    if (state.isBusy || state.suite == null) {
      return;
    }

    final suite = state.suite!;
    emit(
      state.copyWith(
        isGeneratingScenarios: true,
        clearActionError: true,
        clearInfoMessage: true,
      ),
    );

    final scenariosResult = await _simulationRepository.generateScenarios(
      suite.id,
    );
    if (scenariosResult.failure != null) {
      emit(
        state.copyWith(
          isGeneratingScenarios: false,
          actionError: scenariosResult.failure!.message,
        ),
      );
      return;
    }

    final refreshedSuite = await _simulationRepository.getTestSuite(suite.id);
    emit(
      state.copyWith(
        isGeneratingScenarios: false,
        suite: refreshedSuite.suite ?? suite,
        scenarios: scenariosResult.scenarios!,
        currentStep: 3,
        infoMessage:
            'Generated ${scenariosResult.scenarios!.length} financial test scenarios.',
      ),
    );
  }

  Future<void> approveSuite() async {
    if (state.isBusy || state.suite == null) {
      return;
    }

    final suite = state.suite!;
    emit(
      state.copyWith(
        isApproving: true,
        clearActionError: true,
        clearInfoMessage: true,
      ),
    );

    final approvalResult = await _simulationRepository.approveTestSuite(
      suite.id,
    );
    if (approvalResult.failure != null) {
      emit(
        state.copyWith(
          isApproving: false,
          actionError: approvalResult.failure!.message,
        ),
      );
      return;
    }

    final refreshedSuite = await _simulationRepository.getTestSuite(suite.id);
    emit(
      state.copyWith(
        isApproving: false,
        suite: refreshedSuite.suite ?? suite,
        infoMessage:
            'Test suite approved and locked. Ready for Stripe Test Clock simulation in Step 16.',
      ),
    );
  }
}
