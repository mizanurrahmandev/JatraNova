import 'package:flutter/foundation.dart';
import 'package:injectable/injectable.dart';

/// Lightweight in-memory signal notifying mounted ticket list shells (such as
/// `MyTicketsPage`) to reload authoritative SQLite state after mutations like
/// Ticket Flex acceptance.
@lazySingleton
class TicketMutationSignal extends ChangeNotifier {
  void notifyChanged() {
    notifyListeners();
  }
}
