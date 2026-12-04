import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:employeeos/view/hiring/data/index.dart';
import 'package:employeeos/view/hiring/domain/index.dart';
import 'package:employeeos/view/hiring/presentation/index.dart';

class HiringPage extends StatelessWidget {
  const HiringPage({super.key});

  @override
  Widget build(BuildContext context) {
    final repository = HiringRepositoryImpl(
      HiringRemoteDatasource(Supabase.instance.client),
    );

    return BlocProvider(
      create: (_) => HiringBloc(
        getHiringDashboard: GetHiringDashboard(repository),
        getHiringJobOptions: GetHiringJobOptions(repository),
        getHiringHrOptions: GetHiringHrOptions(repository),
      )..add(const HiringLoadRequested()),
      child: const HiringView(),
    );
  }
}
