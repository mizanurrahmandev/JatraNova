import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_bloc.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/bloc/saved_passengers_event.dart';
import 'package:jatra_nova/features/saved_passengers/presentation/widgets/saved_passenger_form_view.dart';

/// Authenticated screen to edit an existing Saved Passenger loaded via
/// [SavedPassengersBloc].
class EditSavedPassengerPage extends StatelessWidget {
  const EditSavedPassengerPage({super.key, required this.passengerId});

  final String passengerId;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<SavedPassengersBloc>(
      create: (_) =>
          getIt<SavedPassengersBloc>()
            ..add(SavedPassengerByIdRequested(passengerId)),
      child: SavedPassengerFormView(isEditMode: true, passengerId: passengerId),
    );
  }
}
