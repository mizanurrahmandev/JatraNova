import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:jatra_nova/core/constants/app_spacing.dart';
import 'package:jatra_nova/core/di/injection.dart';
import 'package:jatra_nova/core/localization/locale_bloc.dart';
import 'package:jatra_nova/core/localization/locale_state.dart';
import 'package:jatra_nova/core/route/route_config.dart';
import 'package:jatra_nova/features/handover/domain/entities/ticket_flex_route_args.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_receiver_event.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_bloc.dart';
import 'package:jatra_nova/features/handover/presentation/bloc/ticket_flex_sender_event.dart';
import 'package:jatra_nova/features/handover/presentation/widgets/ticket_flex_incoming_view.dart';
import 'package:jatra_nova/features/handover/presentation/widgets/ticket_flex_outgoing_view.dart';
import 'package:jatra_nova/l10n/app_localizations.dart';

LocaleBloc? _watchHubLocaleBloc(BuildContext context) {
  try {
    return BlocProvider.of<LocaleBloc>(context, listen: true);
  } catch (_) {
    return null;
  }
}

/// Protected Ticket Flex Hub screen (`RoutePath.exchange`) hosting Outgoing
/// sender requests and Incoming receiver requests under strict role/entity
/// separation (`D7A`, `D7B`).
class TicketFlexHubPage extends StatefulWidget {
  const TicketFlexHubPage({
    super.key,
    TicketFlexHubArgs? args,
    this.senderBloc,
    this.receiverBloc,
  }) : args = args ?? const TicketFlexHubArgs();

  final TicketFlexHubArgs args;
  final TicketFlexSenderBloc? senderBloc;
  final TicketFlexReceiverBloc? receiverBloc;

  @override
  State<TicketFlexHubPage> createState() => _TicketFlexHubPageState();
}

class _TicketFlexHubPageState extends State<TicketFlexHubPage> {
  late final TicketFlexSenderBloc _senderBloc;
  late final TicketFlexReceiverBloc _receiverBloc;
  late final bool _ownsSenderBloc;
  late final bool _ownsReceiverBloc;
  late TicketFlexHubTab _selectedTab;
  String? _lastLocaleCode;

  @override
  void initState() {
    super.initState();
    _selectedTab = widget.args.initialTab;
    _ownsSenderBloc = widget.senderBloc == null;
    _ownsReceiverBloc = widget.receiverBloc == null;
    _senderBloc = widget.senderBloc ?? getIt<TicketFlexSenderBloc>();
    _receiverBloc = widget.receiverBloc ?? getIt<TicketFlexReceiverBloc>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localeCode = Localizations.localeOf(context).languageCode;
    if (_lastLocaleCode == null) {
      _lastLocaleCode = localeCode;
      if (_ownsSenderBloc) {
        _senderBloc.add(
          TicketFlexSenderRequestsRequested(languageCode: localeCode),
        );
      }
      if (_ownsReceiverBloc) {
        _receiverBloc.add(TicketFlexReceiverStarted(languageCode: localeCode));
      }
      return;
    }
    if (_lastLocaleCode != localeCode) {
      _lastLocaleCode = localeCode;
      _refreshAll(localeCode);
    }
  }

  @override
  void didUpdateWidget(covariant TicketFlexHubPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.args != widget.args) {
      setState(() {
        _selectedTab = widget.args.initialTab;
      });
    }
  }

  @override
  void dispose() {
    if (_ownsSenderBloc) {
      _senderBloc.close();
    }
    if (_ownsReceiverBloc) {
      _receiverBloc.close();
    }
    super.dispose();
  }

  void _refreshAll(String localeCode) {
    if (_ownsSenderBloc) {
      _senderBloc.add(
        TicketFlexSenderRefreshRequested(languageCode: localeCode),
      );
    }
    if (_ownsReceiverBloc) {
      _receiverBloc.add(
        TicketFlexReceiverRefreshRequested(languageCode: localeCode),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final watchedLocale = _watchHubLocaleBloc(context);
    final localeCode =
        watchedLocale?.state.locale.languageCode ??
        Localizations.localeOf(context).languageCode;

    final scaffold = Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('ticket_flex_hub_back_button'),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () {
            final router = GoRouter.maybeOf(context);
            if (router != null && router.canPop()) {
              router.pop();
            } else {
              router?.go(RoutePath.home);
            }
          },
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
        ),
        title: Text(l10n.ticketFlexTitle),
        actions: <Widget>[
          IconButton(
            key: const Key('ticket_flex_hub_refresh_button'),
            tooltip: l10n.refreshActionLabel,
            onPressed: () {
              _senderBloc.add(
                TicketFlexSenderRefreshRequested(languageCode: localeCode),
              );
              _receiverBloc.add(
                TicketFlexReceiverRefreshRequested(languageCode: localeCode),
              );
            },
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md.w,
                    AppSpacing.md.h,
                    AppSpacing.md.w,
                    AppSpacing.xs.h,
                  ),
                  child: SegmentedButton<TicketFlexHubTab>(
                    key: const Key('ticket_flex_hub_tab_selector'),
                    segments: <ButtonSegment<TicketFlexHubTab>>[
                      ButtonSegment<TicketFlexHubTab>(
                        value: TicketFlexHubTab.outgoing,
                        label: Text(l10n.ticketFlexOutgoingTab),
                        icon: const Icon(Icons.call_made_rounded),
                      ),
                      ButtonSegment<TicketFlexHubTab>(
                        value: TicketFlexHubTab.incoming,
                        label: Text(l10n.ticketFlexIncomingTab),
                        icon: const Icon(Icons.call_received_rounded),
                      ),
                    ],
                    selected: <TicketFlexHubTab>{_selectedTab},
                    onSelectionChanged: (Set<TicketFlexHubTab> next) {
                      if (next.isEmpty) {
                        return;
                      }
                      setState(() {
                        _selectedTab = next.first;
                      });
                    },
                  ),
                ),
                Expanded(
                  child: _selectedTab == TicketFlexHubTab.outgoing
                      ? TicketFlexOutgoingView(
                          localeCode: localeCode,
                          highlightRequestId: widget.args.highlightRequestId,
                        )
                      : TicketFlexIncomingView(
                          localeCode: localeCode,
                          highlightRequestId: widget.args.highlightRequestId,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<TicketFlexSenderBloc>.value(value: _senderBloc),
        BlocProvider<TicketFlexReceiverBloc>.value(value: _receiverBloc),
      ],
      child: watchedLocale == null
          ? scaffold
          : BlocListener<LocaleBloc, LocaleState>(
              listenWhen: (LocaleState prev, LocaleState curr) =>
                  prev.locale.languageCode != curr.locale.languageCode,
              listener: (BuildContext context, LocaleState curr) {
                _refreshAll(curr.locale.languageCode);
              },
              child: scaffold,
            ),
    );
  }
}
