import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/widgets/saved_passenger_form_view.dart';

/// Authenticated screen to add a new Saved Friend or Family passenger profile.
class AddSavedPassengerPage extends StatelessWidget {
  const AddSavedPassengerPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SavedPassengersBloc>(
      create: (_) => getIt<SavedPassengersBloc>(),
      child: const SavedPassengerFormView(isEditMode: false),
    );
  }
}
