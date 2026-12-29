part of 'dashboard.dart';

const _statuses = {
  'all': 'All',
  'published': 'Published',
  'not_published': 'Not published',
};
const _roles = {'all': 'All', 'renter': 'Renters', 'property_owner': 'Owners'};

class _DirectorySearch extends StatelessWidget {
  const _DirectorySearch({
    required this.search,
    required this.hasSearch,
    required this.busy,
    required this.users,
    required this.selected,
    required this.onSearch,
  });
  final bool busy, hasSearch;
  final bool users;
  final String selected;
  final void Function(String, String) onSearch;
  final TextEditingController search;
  void submit() => onSearch(search.text.trim(), selected);

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      TextField(
        controller: search,
        readOnly: busy,
        autocorrect: false,
        enableSuggestions: false,
        maxLength: 60,
        textInputAction: TextInputAction.search,
        onSubmitted: busy ? null : (_) => submit(),
        decoration: InputDecoration(
          labelText: users ? 'Search by username' : 'Name, address or owner',
          counterText: '',
          suffixIcon: IconButton(
            tooltip: users ? 'Search users' : 'Search listings',
            onPressed: busy ? null : submit,
            icon: const Icon(Icons.search),
          ),
        ),
      ),
      Wrap(
        spacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final option in (users ? _roles : _statuses).entries)
            ChoiceChip(
              label: Text(option.value),
              showCheckmark: false,
              selected: selected == option.key,
              onSelected: busy
                  ? null
                  : (_) => onSearch(search.text.trim(), option.key),
            ),
          ValueListenableBuilder(
            valueListenable: search,
            builder: (context, value, _) =>
                !hasSearch && value.text.isEmpty && selected == 'all'
                ? const SizedBox.shrink()
                : TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            search.clear();
                            onSearch('', 'all');
                          },
                    child: const Text('Reset'),
                  ),
          ),
        ],
      ),
    ],
  );
}
