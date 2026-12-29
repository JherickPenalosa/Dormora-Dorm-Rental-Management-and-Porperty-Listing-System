part of 'dashboard.dart';

List<Widget> _userResults(BuildContext context, Map report) {
  final theme = Theme.of(context);
  final summary = report['summary'];
  final renters = summary['total_renters'],
      owners = summary['total_property_owners'];
  final matched = report['pagination']['matched_users'];
  final query = report['filters']?['search'] ?? '';
  final rows = report['users'] as List;
  return [
    Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            "All accounts · $renters ${renters == 1 ? 'renter' : 'renters'} · $owners ${owners == 1 ? 'owner' : 'owners'}",
            style: theme.textTheme.bodySmall,
          ),
          Text(
            '${matched ?? rows.length} ${(matched ?? rows.length) == 1 ? "match" : "matches"}${query.isEmpty ? "" : " for “$query”"}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    ),
    if (rows.isEmpty)
      const Card.outlined(
        child: ListTile(
          leading: Icon(Icons.person_search_outlined),
          title: Text('No matching accounts'),
          subtitle: Text('Try another username or reset the filters.'),
        ),
      ),
    for (final row in rows) _AccountCard(row),
  ];
}

class _AccountCard extends StatelessWidget {
  const _AccountCard(this.user);
  final Map user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final String name = user['username'];
    final owner = user['role'] == 'property_owner';
    final active = user['account_status'] == 'active';
    final verified = user['email_verified'] == true;
    final roleTone = owner ? colors.tertiary : colors.primary;
    final warning = theme.brightness == Brightness.dark
        ? Colors.amber.shade200
        : Colors.brown.shade800;

    Widget badge(IconData icon, String label, Color tone) => Container(
      decoration: BoxDecoration(
        color: tone.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      child: Wrap(
        spacing: 5,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(icon, size: 16, color: tone),
          Text(
            label,
            style: theme.textTheme.labelMedium?.copyWith(
              color: tone,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );

    return Card.outlined(
      color: colors.surface,
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: roleTone.withValues(alpha: .12),
                  foregroundColor: roleTone,
                  child: Text(
                    name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        "User #${user['user_id']}",
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                badge(
                  owner ? Icons.domain : Icons.key_outlined,
                  owner ? 'Property owner' : 'Renter',
                  roleTone,
                ),
                badge(
                  active ? Icons.check_circle_outline : Icons.info_outline,
                  active ? 'Active' : readable(user['account_status']),
                  active ? colors.primary : warning,
                ),
              ],
            ),
            const Divider(height: 1),
            Row(
              children: [
                Icon(
                  verified
                      ? Icons.mark_email_read_outlined
                      : Icons.mail_outline,
                  size: 18,
                  color: verified ? colors.primary : warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    verified ? 'Email verified' : 'Email unverified',
                    style: theme.textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
