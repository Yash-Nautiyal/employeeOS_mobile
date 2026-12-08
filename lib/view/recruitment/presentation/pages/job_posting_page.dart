import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:employeeos/view/recruitment/presentation/index.dart';

class JobPostingPage extends StatelessWidget {
  const JobPostingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<JobPostingBloc>(
      create: (_) =>
          JobPostingInjection.createBloc()..add(const LoadJobPostingsEvent()),
      child: const JobPostingView(),
    );
  }
}
