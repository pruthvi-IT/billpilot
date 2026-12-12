import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../cubit/test_suite_workflow_cubit.dart';
import '../widgets/test_suite_workflow_view.dart';

class ReviewTestSuitePage extends StatefulWidget {
  const ReviewTestSuitePage({required this.suiteId, super.key});

  final String suiteId;

  @override
  State<ReviewTestSuitePage> createState() => _ReviewTestSuitePageState();
}

class _ReviewTestSuitePageState extends State<ReviewTestSuitePage> {
  late final TestSuiteWorkflowCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = getIt<TestSuiteWorkflowCubit>()
      ..initializeExisting(widget.suiteId);
  }

  @override
  void didUpdateWidget(covariant ReviewTestSuitePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.suiteId != widget.suiteId) {
      _cubit.initializeExisting(widget.suiteId);
    }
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
      child: const TestSuiteWorkflowView(title: 'Review Billing Test Suite'),
    );
  }
}
