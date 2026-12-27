import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/forum.dart';
import 'package:memo_places_mobile/Objects/place.dart';
import 'package:memo_places_mobile/forum/forum_member.dart';
import 'package:memo_places_mobile/forum/forum_widgets.dart';
import 'package:memo_places_mobile/forum/thread_form.dart';
import 'package:memo_places_mobile/forum/thread_page.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/format.dart';
import 'package:memo_places_mobile/shared/paged_list.dart';
import 'package:memo_places_mobile/theme/app_colors.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// A place and the conversations about it. Pops with the id of the place when
/// the user wants to see it on the map.
class ForumPlacePage extends StatefulWidget {
  final int placeId;

  const ForumPlacePage(this.placeId, {super.key});

  @override
  State<ForumPlacePage> createState() => _ForumPlacePageState();
}

class _ForumPlacePageState extends State<ForumPlacePage>
    with ForumMember<ForumPlacePage>, FollowsForum<ForumPlacePage> {
  late final ForumRepository _forum = context.read<ForumRepository>();
  late final PagedList<ForumThread> _threads = PagedList(
    pageSize: ForumRepository.pageSize,
    idOf: (thread) => thread.id,
    fetch: (skip, _) => _forum.threads(widget.placeId, sort: _sort, skip: skip),
  );
  ThreadSort _sort = ThreadSort.active;
  Place? _place;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _threads.dispose();
    super.dispose();
  }

  Future<void> _load() => (_loadPlace(), _threads.reload()).wait;

  Future<void> _refresh() async {
    await _load();
    final error = _error;
    if (mounted && error != null && _place != null) {
      showErrorToast(errorMessage(error));
    }
  }

  Future<void> _loadPlace() async {
    try {
      final place = await context.read<PlacesRepository>().getById(
        widget.placeId,
      );
      if (!mounted) return;
      setState(() {
        _place = place;
        _error = null;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      final hidden = error is ApiException && error.statusCode == 404;
      setState(() {
        _error = hidden
            ? ApiException(LocaleKeys.forum_place_hidden.tr(), 404)
            : error;
      });
    }
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  @override
  void onSignedIn() => _threads.reload(keepLength: true);

  @override
  void onForumChanged() => _threads.reload(keepLength: true);

  Future<void> _addThread(Place place) async {
    if (isGuest) {
      await signIn();
      if (!mounted || isGuest) return;
    }
    await Navigator.push(
      context,
      forumRoute<bool>(
        ThreadForm(placeId: place.id, placeName: place.placeName),
      ),
    );
    if (!mounted) return;
    loadSession();
    catchUp();
  }

  Future<void> _openThread(Place place, ForumThread thread) async {
    await Navigator.push(
      context,
      forumRoute<void>(
        ThreadPage(threadId: thread.id, placeName: place.placeName),
      ),
    );
    if (!mounted) return;
    loadSession();
    catchUp();
  }

  @override
  Widget build(BuildContext context) {
    final place = _place;
    return AppPage(
      title: LocaleKeys.forum.tr(),
      action: place == null
          ? null
          : FilledButton.icon(
              onPressed: () => _addThread(place),
              icon: const Icon(Icons.add),
              label: Text(LocaleKeys.new_thread.tr()),
            ),
      body: place == null
          ? _error == null
                ? const Center(child: CircularProgressIndicator())
                : LoadError(error: _error, onRetry: _retry)
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListenableBuilder(
                listenable: _threads,
                builder: (context, _) => CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      sliver: SliverToBoxAdapter(
                        child: _PlaceHeader(
                          place: place,
                          onMap: () => Navigator.pop(context, place.id),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      sliver: _list(context, place),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.only(bottom: 20),
                      sliver: SliverPagedFooter(_threads),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _list(BuildContext context, Place place) {
    final threads = _threads.items;
    if (threads.isEmpty) {
      return SliverToBoxAdapter(
        child: _threads.loading
            ? const Padding(
                padding: EdgeInsets.all(32),
                child: Center(child: CircularProgressIndicator()),
              )
            : _threads.error != null
            ? const SizedBox.shrink()
            : const _NoThreads(),
      );
    }
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          sliver: SliverToBoxAdapter(
            child: SortHeader<ThreadSort>(
              // The server doesn't count them, so only a complete list has
              // its number.
              title: _threads.hasMore
                  ? ''
                  : LocaleKeys.forum_threads.plural(threads.length),
              selected: _sort,
              options: {
                ThreadSort.active: LocaleKeys.sort_active.tr(),
                ThreadSort.newest: LocaleKeys.sort_newest.tr(),
                ThreadSort.popular: LocaleKeys.sort_popular.tr(),
              },
              onChanged: (sort) {
                setState(() => _sort = sort);
                _threads.reload(changed: true);
              },
            ),
          ),
        ),
        SliverOpacity(
          opacity: _threads.reloading ? 0.55 : 1,
          sliver: SliverCardList(
            count: threads.length,
            itemBuilder: (_, index, corners) => _ThreadRow(
              thread: threads[index],
              corners: corners,
              onTap: () => _openThread(place, threads[index]),
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaceHeader extends StatelessWidget {
  final Place place;
  final VoidCallback onMap;

  const _PlaceHeader({required this.place, required this.onMap});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final language = Localizations.localeOf(context).languageCode;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: PlaceImage(
                  url: place.images.firstOrNull?.url,
                  width: 92,
                  height: 92,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.placeName,
                      style: textTheme.titleLarge!.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: 6),
                    CategoryChips([
                      for (final category in [
                        place.sortofCategory,
                        place.periodCategory,
                      ].nonNulls)
                        category.label(language),
                    ]),
                  ],
                ),
              ),
            ],
          ),
          if (place.description.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              place.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: metaStyle(context).copyWith(fontSize: 13.5),
            ),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.only(right: 12),
              ),
              onPressed: onMap,
              icon: const Icon(Icons.place_outlined, size: 24),
              label: Text(LocaleKeys.forum_on_map.tr()),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoThreads extends StatelessWidget {
  const _NoThreads();

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
        child: Column(
          children: [
            Icon(Icons.forum_outlined, color: color),
            const SizedBox(height: 8),
            Text(
              LocaleKeys.forum_empty.tr(),
              textAlign: TextAlign.center,
              style: TextStyle(color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _ThreadRow extends StatelessWidget {
  final ForumThread thread;
  final BorderRadius corners;
  final VoidCallback onTap;

  const _ThreadRow({
    required this.thread,
    required this.corners,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final lastReply = thread.lastReply;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        borderRadius: corners,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              UserAvatar(userId: thread.authorId, name: thread.authorName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            thread.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleMedium!.copyWith(
                              fontSize: 15.5,
                            ),
                          ),
                        ),
                        if (isWithinDay(thread.createdAt))
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: TintedLabel(
                              LocaleKeys.badge_new.tr(),
                              background: TerraColors.primaryTint(scheme),
                              color: TerraColors.of(context).onPrimaryTint,
                            ),
                          ),
                      ],
                    ),
                    Text(
                      // One line, whatever the paragraphs.
                      thread.content.replaceAll(RegExp(r'\s+'), ' '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: metaStyle(context).copyWith(fontSize: 13.5),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      authorName(thread),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: metaStyle(context).copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        IconCount(
                          icon: thread.liked
                              ? Icons.favorite
                              : Icons.favorite_border,
                          count: thread.likes,
                          semantics: LocaleKeys.forum_likes.plural(
                            thread.likes,
                          ),
                          color: thread.liked ? scheme.primary : null,
                        ),
                        const SizedBox(width: 14),
                        IconCount(
                          icon: Icons.chat_bubble_outline,
                          count: thread.replies,
                          semantics: LocaleKeys.forum_replies.plural(
                            thread.replies,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: lastReply == null
                                ? Text(
                                    LocaleKeys.no_replies.tr(),
                                    style: metaStyle(context),
                                  )
                                : AgoText(
                                    lastReply,
                                    text: (time) => LocaleKeys.last_reply.tr(
                                      namedArgs: {'time': time},
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
