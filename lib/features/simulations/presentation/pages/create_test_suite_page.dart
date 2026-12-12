import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../cubit/test_suite_workflow_cubit.dart';
import '../widgets/test_suite_workflow_view.dart';

class CreateTestSuitePage extends StatefulWidget {
  const CreateTestSuitePage({this.initialProjectId, super.key});

  final String? initialProjectId;

  @override
  State<CreateTestSuitePage> createState() => _CreateTestSuitePageState();
}

class _CreateTestSuitePageState extends State<CreateTestSuitePage> {
  late final TestSuiteWorkflowCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = getIt<TestSuiteWorkflowCubit>()
      ..initializeNew(initialProjectId: widget.initialProjectId);
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      child: const TestSuiteWorkflowView(title: 'New Billing Simulation'),
    );
  }
}
