import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../core/network/api.dart';
import 'feed.dart';
import 'renter_intro.dart';
import 'inquiry.dart';

class Discovery extends StatefulWidget {
  const Discovery({
    super.key,
    required this.api,
    required this.expired,
    required this.onSent,
    required this.inbox,
  });
  final DormoraApi api;
  final VoidCallback expired, onSent, inbox;
  @override
  State<Discovery> createState() => DiscoveryState();
}

class DiscoveryState extends State<Discovery> {
  final search = TextEditingController();
  final results = ScrollController(keepScrollOffset: false);
  final photos = <String, Future<Uint8List>>{};
  Timer? debounce;
  int generation = 0, sort = 0;
  bool available = false, loading = true;
  List<Map> listings = [];
  int? selected;
  double offset = 0;
  Map? detail;
  String? error;
  final form = GlobalKey<InquiryState>();
  @override
  void initState() {
    super.initState();
    refresh();
  }

  @override
  void dispose() {
    debounce?.cancel();
    search.dispose();
    results.dispose();
    super.dispose();
  }

  bool get sending => form.currentState?.sending == true;
  bool back() {
    if (selected == null) return false;
    if (form.currentState?.sending == true) return true;
    generation++;
    setState(() {
      selected = null;
      detail = null;
      error = null;
      loading = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && results.hasClients) {
        results.jumpTo(offset.clamp(0, results.position.maxScrollExtent));
      }
    });
    return true;
  }

  Future<void> refresh() async {
    if (form.currentState?.sending == true) return;
    debounce?.cancel();
    final id = ++generation;
    final property = selected;
    setState(() {
      loading = true;
      error = null;
      photos.clear();
    });
    try {
      final data = property == null
          ? await widget.api.searchDorms(search.text.trim())
          : await widget.api.renterData('renter/discovery/$property');
      if (!mounted || id != generation) return;
      if (property == null) {
        listings = (data['properties'] as List).whereType<Map>().toList();
      } else {
        final item = data['property'];
        if (item is! Map || item['id'] != property) {
          throw const FormatException();
        }
        detail = item;
        form.currentState?.check();
      }
    } catch (e) {
      if (!mounted || id != generation) return;
      if (e is DioException && e.response?.statusCode == 401) {
        widget.expired();
        return;
      }
      error = e is DioException && e.response?.statusCode == 404
          ? 'This listing is no longer available.'
          : 'Could not load rental information. Check your connection.';
    } finally {
      if (mounted && id == generation) setState(() => loading = false);
    }
  }

  void changed(String value) {
    debounce?.cancel();
    generation++;
    if (results.hasClients) results.jumpTo(0);
    setState(() {
      loading = true;
      error = null;
      listings = [];
    });
    debounce = Timer(const Duration(milliseconds: 350), refresh);
  }

  Future<Uint8List> photo(String url) async {
    try {
      return await widget.api.dormPhoto(url);
    } on DioException catch (e) {
      if (mounted && e.response?.statusCode == 401) widget.expired();
      rethrow;
    }
  }

  Widget image(dynamic url, String name, {bool full = false}) {
    final fallback = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: const Center(child: Icon(Icons.apartment, size: 42)),
    );
    if (url is! String || url.isEmpty) return fallback;
    return FutureBuilder<Uint8List>(
      key: ValueKey(url),
      future: photos.putIfAbsent(url, () => photo(url)),
      builder: (_, snap) {
        if (snap.hasError) return fallback;
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return Image.memory(
          snap.data!,
          fit: full ? BoxFit.contain : BoxFit.cover,
          semanticLabel: name,
          errorBuilder: (_, _, _) => fallback,
        );
      },
    );
  }

  Widget card(Map p, {bool expanded = false}) {
    final theme = Theme.of(context), colors = theme.colorScheme;
    final name = p['name'] ?? 'Rental';
    final rooms = p['available_rooms'] ?? 0;
    final images =
        (p['photo_urls'] as List?)?.whereType<String>().toList() ?? [];
    return Card(
      margin: const EdgeInsets.only(bottom: 18),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      color: colors.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (expanded && images.isNotEmpty)
            Gallery(
              key: ValueKey(images.length),
              urls: images,
              name: name,
              image: image,
            )
          else
            AspectRatio(
              aspectRatio: 1.75,
              child: image(p['cover_photo_url'], name),
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  name,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 19,
                      color: colors.primary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        p['address'] ?? 'Address unavailable',
                        style: TextStyle(color: colors.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
                Divider(height: 26, color: colors.outlineVariant),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Text(
                      "${peso(p['monthly_rent'])} / month",
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.primary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: rooms == 0
                            ? colors.surfaceContainerHighest
                            : colors.primary.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        rooms == 0
                            ? 'Full'
                            : "$rooms ${rooms == 1 ? 'room' : 'rooms'} available",
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: rooms == 0
                              ? colors.onSurfaceVariant
                              : colors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (expanded) ...[
                  Text(
                    'About this property',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  p['description'] ?? 'No description provided.',
                  maxLines: expanded ? null : 2,
                  overflow: expanded
                      ? TextOverflow.visible
                      : TextOverflow.ellipsis,
                ),
                if (!expanded) ...[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    iconAlignment: IconAlignment.end,
                    icon: const Icon(Icons.arrow_forward, size: 18),
                    onPressed: loading || p['id'] is! int
                        ? null
                        : () {
                            offset = results.offset;
                            selected = p['id'];
                            refresh();
                          },
                    label: const Text('View details'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    InputDecoration field() => InputDecoration(
      filled: true,
      fillColor: colors.surfaceContainerLowest,
      prefixIconColor: colors.primary,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: colors.outlineVariant),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );
    final list = listings
        .where((p) => !available || p['available_rooms'] > 0)
        .toList();
    num price(Map p) => num.tryParse("${p['monthly_rent']}") ?? 0;
    if (sort == 1) list.sort((a, b) => price(a).compareTo(price(b)));
    if (sort == 2) list.sort((a, b) => price(b).compareTo(price(a)));
    if (sort == 3) {
      list.sort((a, b) => b['available_rooms'].compareTo(a['available_rooms']));
    }
    final failure = Column(
      children: [
        Text(error ?? ''),
        TextButton(onPressed: refresh, child: const Text('Retry')),
      ],
    );
    const padding = EdgeInsets.all(16);
    if (selected != null) {
      return SingleChildScrollView(
        key: ValueKey(selected),
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: back,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Back to results'),
              ),
            ),
            if (loading) const LinearProgressIndicator(),
            if (error != null)
              failure
            else if (detail != null) ...[
              card(detail!, expanded: true),
              Inquiry(
                key: form,
                api: widget.api,
                id: selected!,
                available: (detail!['available_rooms'] ?? 0) > 0,
                expired: widget.expired,
                onSent: widget.onSent,
                inbox: widget.inbox,
              ),
            ],
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: refresh,
      child: ListView.builder(
        controller: results,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: padding,
        itemCount: 1 + (error == null ? list.length : 0),
        itemBuilder: (context, i) {
          if (i > 0) return card(list[i - 1]);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RenterIntro(
                title: 'Find your next space.',
                subtitle: 'Compare rent, photos and available rooms.',
                art: Image.asset(
                  'assets/images/dorm-discovery.png',
                  width: MediaQuery.sizeOf(context).width < 360 ? 76 : 100,
                  height: 96,
                  cacheWidth: 320,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: search,
                onChanged: changed,
                onSubmitted: (_) => refresh,
                textInputAction: TextInputAction.search,
                maxLength: 100,
                decoration: field().copyWith(
                  counterText: '',
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Name or address',
                  suffixIcon: search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            search.clear();
                            changed('');
                          },
                          icon: const Icon(Icons.close),
                        ),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: sort,
                isExpanded: true,
                decoration: field().copyWith(
                  labelText: 'Sort by',
                  prefixIcon: const Icon(Icons.tune),
                ),
                itemHeight: null,
                items: const [
                  DropdownMenuItem(value: 0, child: Text('Newest listings')),
                  DropdownMenuItem(value: 1, child: Text('Lowest rent')),
                  DropdownMenuItem(value: 2, child: Text('Highest rent')),
                  DropdownMenuItem(
                    value: 3,
                    child: Text('Most rooms available'),
                  ),
                ],
                onChanged: (v) => setState(() => sort = v ?? 0),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Available rooms only'),
                value: available,
                onChanged: (v) => setState(() => available = v),
              ),
              if (loading)
                const LinearProgressIndicator()
              else if (error != null)
                failure
              else
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 14),
                  child: Text(
                    list.isEmpty
                        ? 'No matches. Try another search or change the filter.'
                        : "${list.length} ${list.length == 1 ? 'property' : 'properties'} found",
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class Gallery extends StatefulWidget {
  const Gallery({
    super.key,
    required this.urls,
    required this.image,
    required this.name,
  });
  final List<String> urls;
  final String name;
  final Widget Function(dynamic, String, {bool full}) image;
  @override
  State<Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<Gallery> {
  final controller = PageController();
  int index = 0;
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      AspectRatio(
        aspectRatio: 1.6,
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: PageView.builder(
            controller: controller,
            itemCount: widget.urls.length,
            onPageChanged: (i) => setState(() => index = i),
            itemBuilder: (_, i) => InteractiveViewer(
              child: widget.image(
                widget.urls[i],
                '${widget.name} photo ${i + 1}',
                full: true,
              ),
            ),
          ),
        ),
      ),
      if (widget.urls.length > 1)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: 'Previous photo',
              onPressed: index == 0
                  ? null
                  : () => controller.previousPage(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                    ),
              icon: const Icon(Icons.chevron_left),
            ),
            Chip(
              avatar: const Icon(Icons.photo_library_outlined, size: 16),
              label: Text('${index + 1} / ${widget.urls.length}'),
              backgroundColor: Theme.of(context).colorScheme.primary
                  .withValues(alpha: .08),
              side: BorderSide.none,
            ),
            IconButton(
              tooltip: 'Next photo',
              onPressed: index >= widget.urls.length - 1
                  ? null
                  : () => controller.nextPage(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                    ),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
    ],
  );
}
