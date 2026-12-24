import 'dart:async';
import 'dart:ui';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:nex_music/core/services/hive_singleton.dart';
import 'package:nex_music/model/playlistmodel.dart';
import 'package:nex_music/model/songmodel.dart';

// Sort options supported by [ResultFilterWrapper].
enum ResultSortOption {
  relevance,
  popular,
  recent,
  durationAsc,
  durationDesc,
  nameAsc,
  nameDesc,
}

extension ResultSortOptionX on ResultSortOption {
  String get label {
    switch (this) {
      case ResultSortOption.relevance:
        return 'Relevance';
      case ResultSortOption.popular:
        return 'Popular';
      case ResultSortOption.recent:
        return 'Recent';
      case ResultSortOption.durationAsc:
        return 'Duration: Short to Long';
      case ResultSortOption.durationDesc:
        return 'Duration: Long to Short';
      case ResultSortOption.nameAsc:
        return 'Name: A to Z';
      case ResultSortOption.nameDesc:
        return 'Name: Z to A';
    }
  }

  IconData get icon {
    switch (this) {
      case ResultSortOption.relevance:
        return CupertinoIcons.chart_bar_alt_fill;
      case ResultSortOption.popular:
        return CupertinoIcons.flame;
      case ResultSortOption.recent:
        return CupertinoIcons.clock;
      case ResultSortOption.durationAsc:
        return CupertinoIcons.sort_up;
      case ResultSortOption.durationDesc:
        return CupertinoIcons.sort_down;
      case ResultSortOption.nameAsc:
        return LucideIcons300.aArrowDown;
      case ResultSortOption.nameDesc:
        return LucideIcons300.aArrowUp;
    }
  }
}

abstract final class ResultFilterStorageKey {
  static const recentSongs = 'library.recent.songs';
  static const favoriteSongs = 'library.favorite.songs';
  static const downloadedSongs = 'library.downloaded.songs';
  static const createdPlaylists = 'library.playlists.created';
  static const savedPlaylists = 'library.playlists.saved';
  static const savedAlbums = 'library.albums.saved';
  static const savedArtists = 'library.artists.saved';
}

typedef ResultListBuilder<T> = Widget Function(
  BuildContext context,
  List<T> filteredItems,
);

class ResultFilterWrapper<T> extends StatefulWidget {
  final List<T> items;
  final ResultListBuilder<T> builder;

  // Optional external sort option. When null, the wrapper manages its own state.
  final ResultSortOption? sortOption;
  final ResultSortOption initialSortOption;
  final ResultSortOption neutralSortOption;
  final ValueChanged<ResultSortOption>? onSortChanged;

  // Optional external text query filter.
  final String? searchQuery;
  final ValueChanged<String>? onSearchQueryChanged;
  final ValueChanged<bool>? onSearchFocusChanged;
  final String? persistenceKey;

  // Standalone controls for future screens (e.g. Artist tabs).
  final bool showFilterBar;
  final bool showSearchBar;
  // Render the controls and result content as slivers in an existing
  // CustomScrollView (for example, below a collapsing collection header).
  final bool asSliver;
  final String searchPlaceholder;
  final List<ResultSortOption>? availableSortOptions;
  final Widget? emptyState;

  // Field extractors so sorting works uniformly for any model type [T].
  final String Function(T item)? nameOf;
  final int? Function(T item)? viewsOf;
  final String? Function(T item)? dateOf;
  final int? Function(T item)? durationSecondsOf;

  const ResultFilterWrapper({
    super.key,
    required this.items,
    required this.builder,
    this.sortOption,
    this.initialSortOption = ResultSortOption.relevance,
    this.neutralSortOption = ResultSortOption.relevance,
    this.onSortChanged,
    this.searchQuery,
    this.onSearchQueryChanged,
    this.onSearchFocusChanged,
    this.persistenceKey,
    this.showFilterBar = false,
    this.showSearchBar = false,
    this.asSliver = false,
    this.searchPlaceholder = 'Filter results',
    this.availableSortOptions,
    this.emptyState,
    this.nameOf,
    this.viewsOf,
    this.dateOf,
    this.durationSecondsOf,
  });

  // Convenience factory for wrapping a list of [Songmodel] (songs / videos).
  static ResultFilterWrapper<Songmodel> songs({
    Key? key,
    required List<Songmodel> items,
    required ResultListBuilder<Songmodel> builder,
    ResultSortOption? sortOption,
    ResultSortOption initialSortOption = ResultSortOption.relevance,
    ResultSortOption neutralSortOption = ResultSortOption.relevance,
    ValueChanged<ResultSortOption>? onSortChanged,
    String? searchQuery,
    ValueChanged<String>? onSearchQueryChanged,
    ValueChanged<bool>? onSearchFocusChanged,
    String? persistenceKey,
    bool showFilterBar = false,
    bool showSearchBar = false,
    bool asSliver = false,
    String searchPlaceholder = 'Filter songs',
    List<ResultSortOption>? availableSortOptions,
    String? Function(Songmodel item)? dateOf,
    Widget? emptyState,
  }) {
    return ResultFilterWrapper<Songmodel>(
      key: key,
      items: items,
      builder: builder,
      sortOption: sortOption,
      initialSortOption: initialSortOption,
      neutralSortOption: neutralSortOption,
      onSortChanged: onSortChanged,
      searchQuery: searchQuery,
      onSearchQueryChanged: onSearchQueryChanged,
      onSearchFocusChanged: onSearchFocusChanged,
      persistenceKey: persistenceKey,
      showFilterBar: showFilterBar,
      showSearchBar: showSearchBar,
      asSliver: asSliver,
      searchPlaceholder: searchPlaceholder,
      availableSortOptions: availableSortOptions,
      emptyState: emptyState,
      nameOf: (s) => s.songName,
      viewsOf: (s) => s.views,
      dateOf: dateOf ?? ((s) => s.date),
      durationSecondsOf: (s) => parseDurationSeconds(s.duration),
    );
  }

  // Convenience factory for wrapping a list of [PlayListmodel] (playlists / albums).
  static ResultFilterWrapper<PlayListmodel> playlists({
    Key? key,
    required List<PlayListmodel> items,
    required ResultListBuilder<PlayListmodel> builder,
    ResultSortOption? sortOption,
    ResultSortOption initialSortOption = ResultSortOption.relevance,
    ResultSortOption neutralSortOption = ResultSortOption.relevance,
    ValueChanged<ResultSortOption>? onSortChanged,
    String? searchQuery,
    ValueChanged<String>? onSearchQueryChanged,
    ValueChanged<bool>? onSearchFocusChanged,
    String? persistenceKey,
    bool showFilterBar = false,
    bool showSearchBar = false,
    bool asSliver = false,
    String searchPlaceholder = 'Filter playlists',
    List<ResultSortOption>? availableSortOptions,
    Widget? emptyState,
  }) {
    return ResultFilterWrapper<PlayListmodel>(
      key: key,
      items: items,
      builder: builder,
      sortOption: sortOption,
      initialSortOption: initialSortOption,
      neutralSortOption: neutralSortOption,
      onSortChanged: onSortChanged,
      searchQuery: searchQuery,
      onSearchQueryChanged: onSearchQueryChanged,
      onSearchFocusChanged: onSearchFocusChanged,
      persistenceKey: persistenceKey,
      showFilterBar: showFilterBar,
      showSearchBar: showSearchBar,
      asSliver: asSliver,
      searchPlaceholder: searchPlaceholder,
      availableSortOptions: availableSortOptions,
      emptyState: emptyState,
      nameOf: (p) => p.playlistName,
      viewsOf: (p) => p.views,
      dateOf: (p) => p.date,
    );
  }

  @override
  State<ResultFilterWrapper<T>> createState() => _ResultFilterWrapperState<T>();

  // Parses `"MM:SS"` or `"HH:MM:SS"` into total seconds, or null if empty/invalid.
  static int? parseDurationSeconds(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final parts = trimmed.split(':').map(int.tryParse).toList();
    if (parts.any((p) => p == null)) return null;
    if (parts.length == 2) return parts[0]! * 60 + parts[1]!;
    if (parts.length == 3) {
      return parts[0]! * 3600 + parts[1]! * 60 + parts[2]!;
    }
    return null;
  }

  static String? metadataDateValue(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value.toIso8601String();

    try {
      final date = (value as dynamic).toDate();
      if (date is DateTime) return date.toIso8601String();
    } catch (_) {}

    return DateTime.tryParse(value.toString())?.toIso8601String();
  }

  // Parses YouTube / YouTube Music metadata dates such as `"2024"`,
  // `"2 weeks ago"`, `"Jan 15, 2024"`, `"15 Jan 2024"`, or ISO-8601 strings.
  static DateTime? parseMetadataDate(String? raw) {
    if (raw == null) return null;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final iso = DateTime.tryParse(trimmed);
    if (iso != null) return iso;

    final yearOnly = RegExp(r'^(\d{4})$').firstMatch(trimmed);
    if (yearOnly != null) {
      return DateTime(int.parse(yearOnly.group(1)!), 1, 1);
    }

    final lower = trimmed.toLowerCase();
    if (lower.contains('just now') || lower.contains('today')) {
      return DateTime.now();
    }
    if (lower.contains('yesterday')) {
      return DateTime.now().subtract(const Duration(days: 1));
    }

    final relMatch = RegExp(
      r'(\d+)\s+(second|minute|hour|day|week|month|year)s?\s+ago',
      caseSensitive: false,
    ).firstMatch(lower);
    if (relMatch != null) {
      final count = int.parse(relMatch.group(1)!);
      final unit = relMatch.group(2)!.toLowerCase();
      final now = DateTime.now();
      return switch (unit) {
        'second' => now.subtract(Duration(seconds: count)),
        'minute' => now.subtract(Duration(minutes: count)),
        'hour' => now.subtract(Duration(hours: count)),
        'day' => now.subtract(Duration(days: count)),
        'week' => now.subtract(Duration(days: count * 7)),
        'month' => now.subtract(Duration(days: count * 30)),
        'year' => now.subtract(Duration(days: count * 365)),
        _ => null,
      };
    }

    const months = {
      'jan': 1,
      'january': 1,
      'feb': 2,
      'february': 2,
      'mar': 3,
      'march': 3,
      'apr': 4,
      'april': 4,
      'may': 5,
      'jun': 6,
      'june': 6,
      'jul': 7,
      'july': 7,
      'aug': 8,
      'august': 8,
      'sep': 9,
      'sept': 9,
      'september': 9,
      'oct': 10,
      'october': 10,
      'nov': 11,
      'november': 11,
      'dec': 12,
      'december': 12,
    };

    final mdy = RegExp(
      r'\b([A-Za-z]+)\s+(\d{1,2}),?\s+(\d{4})\b',
    ).firstMatch(trimmed);
    if (mdy != null) {
      final m = months[mdy.group(1)!.toLowerCase()];
      if (m != null) {
        return DateTime(
          int.parse(mdy.group(3)!),
          m,
          int.parse(mdy.group(2)!),
        );
      }
    }

    final dmy = RegExp(
      r'\b(\d{1,2})\s+([A-Za-z]+),?\s+(\d{4})\b',
    ).firstMatch(trimmed);
    if (dmy != null) {
      final m = months[dmy.group(2)!.toLowerCase()];
      if (m != null) {
        return DateTime(
          int.parse(dmy.group(3)!),
          m,
          int.parse(dmy.group(1)!),
        );
      }
    }

    final my = RegExp(r'\b([A-Za-z]+)\s+(\d{4})\b').firstMatch(trimmed);
    if (my != null) {
      final m = months[my.group(1)!.toLowerCase()];
      if (m != null) {
        return DateTime(int.parse(my.group(2)!), m, 1);
      }
    }

    return null;
  }
}

class _ResultFilterWrapperState<T> extends State<ResultFilterWrapper<T>>
    with WidgetsBindingObserver {
  late ResultSortOption _internalSort;
  String _internalQuery = '';
  final FocusNode _searchFocusNode = FocusNode();
  bool _keyboardWasVisible = false;

  @override
  void initState() {
    super.initState();
    _internalSort = _restoredSortOption;
    _keyboardWasVisible = _isKeyboardVisible;
    _searchFocusNode.addListener(_handleSearchFocusChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  void _handleSearchFocusChanged() {
    widget.onSearchFocusChanged?.call(_searchFocusNode.hasFocus);
  }

  bool get _isKeyboardVisible {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    return views.isNotEmpty && views.first.viewInsets.bottom > 0;
  }

  @override
  void didChangeMetrics() {
    final keyboardIsVisible = _isKeyboardVisible;
    if (_keyboardWasVisible &&
        !keyboardIsVisible &&
        _searchFocusNode.hasFocus) {
      _searchFocusNode.unfocus();
    }
    _keyboardWasVisible = keyboardIsVisible;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchFocusNode.removeListener(_handleSearchFocusChanged);
    _searchFocusNode.dispose();
    super.dispose();
  }

  ResultSortOption get _restoredSortOption {
    if (widget.sortOption != null || widget.persistenceKey == null) {
      return widget.initialSortOption;
    }

    final savedValue = HiveDataBaseSingleton.instance
        .getResultFilterSortOption(widget.persistenceKey!);
    if (savedValue == null) return widget.initialSortOption;

    for (final option in ResultSortOption.values) {
      if (option.name == savedValue && _isSortOptionAvailable(option)) {
        return option;
      }
    }
    return widget.initialSortOption;
  }

  ResultSortOption get _activeSort => widget.sortOption ?? _internalSort;
  String get _activeQuery => (widget.searchQuery ?? _internalQuery).trim();

  bool get _supportsDuration => widget.durationSecondsOf != null;

  bool _isSortOptionAvailable(ResultSortOption option) {
    final configuredOptions = widget.availableSortOptions;
    if (configuredOptions != null) return configuredOptions.contains(option);
    if ((option == ResultSortOption.durationAsc ||
            option == ResultSortOption.durationDesc) &&
        !_supportsDuration) {
      return false;
    }
    return true;
  }

  void _updateSort(ResultSortOption option) {
    if (widget.sortOption == null) {
      setState(() => _internalSort = option);
    }
    widget.onSortChanged?.call(option);
    final key = widget.persistenceKey;
    if (key != null) {
      unawaited(HiveDataBaseSingleton.instance
          .saveResultFilterSortOption(key, option.name));
    }
  }

  List<T> get _processedItems {
    var list = List<T>.of(widget.items);

    if (_activeQuery.isNotEmpty && widget.nameOf != null) {
      final q = _activeQuery.toLowerCase();
      list = list
          .where((item) => widget.nameOf!(item).toLowerCase().contains(q))
          .toList();
    }

    final sort = _activeSort;
    if (sort == ResultSortOption.relevance) return list;

    // Pair with original index to guarantee stable tie-breaking.
    final indexed =
        List.generate(list.length, (i) => (index: i, item: list[i]));

    int compareNullable<V>(
      V? a,
      V? b,
      int Function(V x, V y) compare, {
      required bool descending,
    }) {
      if (a == null && b == null) return 0;
      if (a == null) return 1;
      if (b == null) return -1;
      return descending ? compare(b, a) : compare(a, b);
    }

    indexed.sort((a, b) {
      int cmp = 0;
      switch (sort) {
        case ResultSortOption.relevance:
          cmp = 0;
        case ResultSortOption.popular:
          if (widget.viewsOf != null) {
            cmp = compareNullable<int>(
              widget.viewsOf!(a.item),
              widget.viewsOf!(b.item),
              (x, y) => x.compareTo(y),
              descending: true,
            );
          }
        case ResultSortOption.recent:
          if (widget.dateOf != null) {
            final dtA =
                ResultFilterWrapper.parseMetadataDate(widget.dateOf!(a.item));
            final dtB =
                ResultFilterWrapper.parseMetadataDate(widget.dateOf!(b.item));
            cmp = compareNullable<DateTime>(
              dtA,
              dtB,
              (x, y) => x.compareTo(y),
              descending: true,
            );
          }
        case ResultSortOption.durationAsc:
          if (widget.durationSecondsOf != null) {
            final dA = widget.durationSecondsOf!(a.item);
            final dB = widget.durationSecondsOf!(b.item);
            cmp = compareNullable<int>(
              (dA != null && dA > 0) ? dA : null,
              (dB != null && dB > 0) ? dB : null,
              (x, y) => x.compareTo(y),
              descending: false,
            );
          }
        case ResultSortOption.durationDesc:
          if (widget.durationSecondsOf != null) {
            final dA = widget.durationSecondsOf!(a.item);
            final dB = widget.durationSecondsOf!(b.item);
            cmp = compareNullable<int>(
              (dA != null && dA > 0) ? dA : null,
              (dB != null && dB > 0) ? dB : null,
              (x, y) => x.compareTo(y),
              descending: true,
            );
          }
        case ResultSortOption.nameAsc:
          if (widget.nameOf != null) {
            cmp = widget.nameOf!(a.item)
                .toLowerCase()
                .compareTo(widget.nameOf!(b.item).toLowerCase());
          }
        case ResultSortOption.nameDesc:
          if (widget.nameOf != null) {
            cmp = widget.nameOf!(b.item)
                .toLowerCase()
                .compareTo(widget.nameOf!(a.item).toLowerCase());
          }
      }
      return cmp != 0 ? cmp : a.index.compareTo(b.index);
    });

    return indexed.map((e) => e.item).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _processedItems;
    final hasNoMatches = filtered.isEmpty && _activeQuery.isNotEmpty;
    final Widget content;
    if (hasNoMatches && widget.emptyState != null) {
      content = widget.emptyState!;
    } else if (hasNoMatches && widget.asSliver) {
      content = const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Text(
            'No matching results',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    } else if (hasNoMatches) {
      content = const Center(
        child: Text(
          'No matching results',
          style: TextStyle(color: Colors.grey),
        ),
      );
    } else {
      content = widget.builder(context, filtered);
    }

    if (widget.asSliver) {
      return SliverMainAxisGroup(
        slivers: [
          if (widget.showFilterBar || widget.showSearchBar)
            SliverPersistentHeader(
              pinned: true,
              delegate: _ResultFilterControlsSliverDelegate(
                child: _IgnoreShowOnScreen(
                  child: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: _buildFilterControls(context),
                  ),
                ),
              ),
            ),
          content,
        ],
      );
    }

    if (!widget.showFilterBar && !widget.showSearchBar) {
      return content;
    }

    return Column(
      children: [
        if (widget.showSearchBar || widget.showFilterBar)
          _buildFilterControls(context),
        Expanded(child: content),
      ],
    );
  }

  Widget _buildFilterControls(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      child: Row(
        children: [
          if (widget.showSearchBar)
            Expanded(
              child: CupertinoSearchTextField(
                focusNode: _searchFocusNode,
                placeholder: widget.searchPlaceholder,
                cursorColor: Theme.of(context).colorScheme.primary,
                onChanged: (value) {
                  setState(() => _internalQuery = value);
                  widget.onSearchQueryChanged?.call(value);
                },
              ),
            )
          else
            const Spacer(),
          if (widget.showFilterBar) ...[
            const SizedBox(width: 6),
            ResultFilterMenuButton(
              selectedOption: _activeSort,
              neutralOption: widget.neutralSortOption,
              supportsDuration: _supportsDuration,
              availableOptions: widget.availableSortOptions,
              onSelected: _updateSort,
            ),
          ],
        ],
      ),
    );
  }
}

class _IgnoreShowOnScreen extends SingleChildRenderObjectWidget {
  const _IgnoreShowOnScreen({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderIgnoreShowOnScreen();
}

class _RenderIgnoreShowOnScreen extends RenderProxyBox {
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
   
  }
}

class _ResultFilterControlsSliverDelegate
    extends SliverPersistentHeaderDelegate {
  static const double _height = 54;

  final Widget child;

  const _ResultFilterControlsSliverDelegate({required this.child});

  @override
  double get minExtent => _height;

  @override
  double get maxExtent => _height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) =>
      child;

  @override
  bool shouldRebuild(_ResultFilterControlsSliverDelegate oldDelegate) =>
      oldDelegate.child != child;
}

// Filter icon button with an iOS-style frosted menu matching [SongOptionsMenu].
class ResultFilterMenuButton extends StatefulWidget {
  final ResultSortOption selectedOption;
  final ValueChanged<ResultSortOption> onSelected;
  final ResultSortOption neutralOption;
  final bool supportsDuration;
  final List<ResultSortOption>? availableOptions;

  const ResultFilterMenuButton({
    super.key,
    required this.selectedOption,
    required this.onSelected,
    this.neutralOption = ResultSortOption.relevance,
    this.supportsDuration = true,
    this.availableOptions,
  });

  @override
  State<ResultFilterMenuButton> createState() => _ResultFilterMenuButtonState();
}

class _ResultFilterMenuButtonState extends State<ResultFilterMenuButton> {
  final GlobalKey _buttonKey = GlobalKey();

  List<ResultSortOption> get _availableOptions =>
      widget.availableOptions ??
      [
        ResultSortOption.relevance,
        ResultSortOption.popular,
        ResultSortOption.recent,
        if (widget.supportsDuration) ...[
          ResultSortOption.durationAsc,
          ResultSortOption.durationDesc,
        ],
        ResultSortOption.nameAsc,
        ResultSortOption.nameDesc,
      ];

  void _showFilterMenu(BuildContext context) {
    final RenderBox? renderBox =
        _buttonKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null) return;

    final Offset offset = renderBox.localToGlobal(Offset.zero);
    final Size buttonSize = renderBox.size;
    final double screenHeight = MediaQuery.of(context).size.height;
    final double screenWidth = MediaQuery.of(context).size.width;

    final bool showAbove = offset.dy > screenHeight / 2;

    const double menuWidth = 250.0;
    const double padding = 16.0;
    const double gap = 4.0;

    double leftPosition = offset.dx + buttonSize.width - menuWidth;
    if (leftPosition + menuWidth > screenWidth - padding) {
      leftPosition = screenWidth - menuWidth - padding;
    } else if (leftPosition < padding) {
      leftPosition = padding;
    }

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss',
      barrierColor: Colors.transparent,
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.pop(dialogContext),
                child: Container(color: Colors.transparent),
              ),
            ),
            Positioned(
              left: leftPosition,
              width: menuWidth,
              top: showAbove ? null : offset.dy + buttonSize.height + gap,
              bottom: showAbove ? screenHeight - offset.dy + gap : null,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: showAbove
                      ? offset.dy - padding - gap
                      : screenHeight -
                          (offset.dy + buttonSize.height) -
                          padding -
                          gap,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: SingleChildScrollView(
                    child: _buildMenuCard(dialogContext),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMenuCard(BuildContext dialogContext) {
    final theme = Theme.of(dialogContext);
    final isDark = theme.brightness == Brightness.dark;
    final options = _availableOptions;

    final items = <Widget>[];
    for (var i = 0; i < options.length; i++) {
      final option = options[i];
      final isSelected = option == widget.selectedOption;
      final defaultTextColor =
          theme.textTheme.bodyMedium?.color ?? theme.colorScheme.onSurface;
      final itemColor =
          isSelected ? theme.colorScheme.primary : defaultTextColor;

      items.add(
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            Navigator.pop(dialogContext);
            widget.onSelected(option);
          },
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            color: Colors.transparent,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    option.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      color: itemColor,
                      letterSpacing: -0.3,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.w400,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(option.icon, color: itemColor, size: 20),
                  ],
                ),
              ],
            ),
          ),
        ),
      );

      if (i != options.length - 1) {
        items.add(
          Container(
            color: Colors.transparent,
            child: Container(
              height: 0.5,
              margin: const EdgeInsets.only(left: 16),
              color: theme.dividerColor,
            ),
          ),
        );
      }
    }

    final content = Container(
      width: 250,
      decoration: BoxDecoration(
        color: isDark ? theme.cardColor : Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.2),
          width: 0.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 50,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: items,
      ),
    );

    if (!isDark) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: content,
        ),
      );
    }

    return content;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isActive = widget.selectedOption != widget.neutralOption &&
        (widget.supportsDuration ||
            (widget.selectedOption != ResultSortOption.durationAsc &&
                widget.selectedOption != ResultSortOption.durationDesc));

    return GestureDetector(
      key: _buttonKey,
      behavior: HitTestBehavior.opaque,
      onTap: () => _showFilterMenu(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              CupertinoIcons.slider_horizontal_3,
              size: 22,
              color: isActive
                  ? Colors.red
                  : theme.colorScheme.onSurface.withValues(alpha: 0.75),
            ),
          ],
        ),
      ),
    );
  }
}
