import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/financial_report.dart';
import '../../domain/repositories/reports_repository.dart';
import 'root_cause_analysis_state.dart';

class RootCauseAnalysisCubit extends Cubit<RootCauseAnalysisState> {
  RootCauseAnalysisCubit({required ReportsRepository reportsRepository})
    : _reportsRepository = reportsRepository,
      super(const RootCauseAnalysisState());

  final ReportsRepository _reportsRepository;

  void seedExisting(BillingAnalysisItem? existing) {
    if (existing != null && state.analysis == null) {
      emit(state.copyWith(analysis: existing, clearError: true));
    }
  }

  Future<void> generateAnalysis(String executionId) async {
    if (state.isGenerating) {
      return;
    }
    emit(state.copyWith(isGenerating: true, clearError: true));

    final result = await _reportsRepository.generateRootCauseAnalysis(
      executionId,
    );
    if (isClosed) {
      return;
    }

    if (result.failure != null) {
      emit(
        state.copyWith(
          isGenerating: false,
          errorMessage: result.failure!.message,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        isGenerating: false,
        analysis: result.analysis,
        clearError: true,
      ),
    );
  }
}
