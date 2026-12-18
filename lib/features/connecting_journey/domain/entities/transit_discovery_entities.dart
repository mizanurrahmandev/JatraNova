import 'package:equatable/equatable.dart';
import 'package:jatra_nova/features/home/domain/entities/home_entities.dart';
import 'package:jatra_nova/features/search/domain/entities/search_criteria.dart';
import 'package:jatra_nova/features/search/domain/entities/search_result_item.dart';

/// Live domain snapshot for Transit Overview & Corridor Discovery, loaded from
/// existing Search domain contracts without duplicating data sources.
class TransitDiscoveryResult extends Equatable {
  const TransitDiscoveryResult({
    required this.stops,
    required this.criteria,
    required this.connectingJourneys,
  });

  final List<StopEntity> stops;
  final SearchCriteria criteria;
  final List<SearchResultItem> connectingJourneys;

  @override
  List<Object?> get props => <Object?>[stops, criteria, connectingJourneys];
}
