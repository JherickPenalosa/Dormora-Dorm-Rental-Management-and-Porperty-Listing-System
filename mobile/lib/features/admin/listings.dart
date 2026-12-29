part of 'dashboard.dart';

List<Widget> _listingResults(BuildContext context, Map report) {
  final theme = Theme.of(context);
  final summary = report['summary'];
  final rows = report['properties'] as List;
  final matched = report['pagination']['matched_listings'] ?? rows.length;
  final query = report['filters']?['search'] ?? '';
  final total = summary['total_listings'];
  final available = summary['available_rooms'];
  return [
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            "Overall · $total ${total == 1 ? 'listing' : 'listings'} · $available ${available == 1 ? 'room' : 'rooms'} available",
            style: theme.textTheme.bodySmall,
          ),
          Text(
            '$matched ${matched == 1 ? "match" : "matches"}${query.isEmpty ? "" : " for “$query”"}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    ),
    if (rows.isEmpty)
      Card.outlined(
        child: ListTile(
          leading: const Icon(Icons.domain_disabled_outlined),
          title: Text(total == 0 ? 'No listings yet' : 'No matching listings'),
          subtitle: total == 0
              ? null
              : const Text('Try another search or reset the filters.'),
        ),
      ),
    for (final row in rows) _ListingCard(row),
  ];
}

class _ListingCard extends StatelessWidget {
  const _ListingCard(this.property);
  final Map property;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final status = property['listing_status'];
    final published = status == 'published';
    final tone = published ? colors.primary : colors.onSurfaceVariant;
    final total = property['total_rooms'] as int;
    final available = property['available_rooms'] as int;
    final valid = total > 0 && available >= 0 && available <= total;
    final availability = valid
        ? "$available of $total ${total == 1 ? 'room' : 'rooms'} available"
        : total == 0 && available == 0
        ? 'No rooms listed'
        : 'Availability unavailable';
    Widget detail(IconData icon, String text) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: colors.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
      ],
    );
    return Card.outlined(
      margin: const EdgeInsets.only(bottom: 12),
      color: colors.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: tone.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 5,
                    children: [
                      Icon(
                        published
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 16,
                        color: tone,
                      ),
                      Text(
                        switch (status) {
                          'published' => 'Published',
                          'not_published' => 'Not published',
                          'draft' => 'Draft',
                          _ => readable(status),
                        },
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: tone,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                if (property['property_id'] != null)
                  Text(
                    "Listing #${property['property_id']}",
                    style: theme.textTheme.bodySmall,
                  ),
              ],
            ),
            Text(
              property['property_name'],
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            detail(
              Icons.person_outline_rounded,
              "Owner · ${property['owner_username']}",
            ),
            detail(Icons.location_on_outlined, property['address']),
            const Divider(height: 4),
            Wrap(
              spacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  peso(property['monthly_rent']),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colors.primary,
                  ),
                ),
                const Text('per month'),
              ],
            ),
            detail(Icons.meeting_room_outlined, availability),
            if (valid)
              LinearProgressIndicator(
                value: available / total,
                semanticsLabel: availability,
                minHeight: 7,
                borderRadius: BorderRadius.circular(8),
                backgroundColor: colors.surfaceContainerHighest,
              ),
          ],
        ),
      ),
    );
  }
}
