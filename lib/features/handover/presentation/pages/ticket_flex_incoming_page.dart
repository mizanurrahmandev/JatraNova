import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_route_args.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_event.dart';
import 'package:jatra_nova/features/handover/presentation/widgets/ticket_flex_incoming_view.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

LocaleBloc? _watchIncomingLocaleBloc(BuildContext context) {
  try {
    return BlocProvider.of<LocaleBloc>(context, listen: true);
  } catch (_) {
    return null;
  }
}

/// Protected Incoming Ticket Flex Requests page (`RoutePath.ticketFlexIncoming`,
/// `D6`, `D7B`).
class TicketFlexIncomingPage extends StatefulWidget {
  const TicketFlexIncomingPage({
    super.key,
    TicketFlexIncomingArgs? args,
    this.receiverBloc,
  }) : args = args ?? const TicketFlexIncomingArgs();

  final TicketFlexIncomingArgs args;
  final TicketFlexReceiverBloc? receiverBloc;

  @override
  State<TicketFlexIncomingPage> createState() => _TicketFlexIncomingPageState();
}

class _TicketFlexIncomingPageState extends State<TicketFlexIncomingPage> {
  late final TicketFlexReceiverBloc _bloc;
  late final bool _ownsBloc;
  String? _lastLocaleCode;

  @override
  void initState() {
    super.initState();
    _ownsBloc = widget.receiverBloc == null;
    _bloc = widget.receiverBloc ?? getIt<TicketFlexReceiverBloc>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localeCode = Localizations.localeOf(context).languageCode;
    if (_lastLocaleCode == null) {
      _lastLocaleCode = localeCode;
      if (_ownsBloc) {
        _bloc.add(TicketFlexReceiverStarted(languageCode: localeCode));
      }
      return;
    }
    if (_lastLocaleCode != localeCode && _ownsBloc) {
      _lastLocaleCode = localeCode;
      _bloc.add(TicketFlexReceiverRefreshRequested(languageCode: localeCode));
    }
  }

  @override
  void dispose() {
    if (_ownsBloc) {
      _bloc.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final watchedLocale = _watchIncomingLocaleBloc(context);
    final localeCode =
        watchedLocale?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;

    final scaffold = Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('ticket_flex_incoming_back_button'),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () {
            final router = GoRouter.maybeOf(context);
            if (router != null && router.canPop()) {
              router.pop();
            } else {
              router?.go(RoutePath.profile);
            }
          },
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
        ),
        title: Text(l10n.ticketFlexIncomingTitle),
        actions: <Widget>[
          IconButton(
            key: const Key('ticket_flex_incoming_refresh_button'),
            tooltip: l10n.refreshActionLabel,
            onPressed: () => _bloc.add(
              TicketFlexReceiverRefreshRequested(languageCode: localeCode),
            ),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680.0),
            child: TicketFlexIncomingView(
              localeCode: localeCode,
              highlightRequestId: widget.args.highlightRequestId,
            ),
          ),
        ),
      ),
    );

    return BlocProvider<TicketFlexReceiverBloc>.value(
      value: _bloc,
      child: watchedLocale == null
          ? scaffold
          : BlocListener<LocaleBloc, LocaleState>(
              listenWhen: (LocaleState prev, LocaleState curr) =>
                  prev.locale.languageCode != curr.locale.languageCode,
              listener: (BuildContext context, LocaleState curr) {
                if (_ownsBloc) {
                  _bloc.add(
                    TicketFlexReceiverRefreshRequested(
                      languageCode: curr.locale.languageCode,
                    ),
                  );
                }
              },
              child: scaffold,
            ),
    );
  }
}
