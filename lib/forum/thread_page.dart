import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:memo_places_mobile/Objects/forum.dart';
import 'package:memo_places_mobile/forum/forum_member.dart';
import 'package:memo_places_mobile/forum/forum_widgets.dart';
import 'package:memo_places_mobile/forum/reply_composer.dart';
import 'package:memo_places_mobile/forum/thread_form.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/forum_repository.dart';
import 'package:memo_places_mobile/shared/app_page.dart';
import 'package:memo_places_mobile/shared/format.dart';
import 'package:memo_places_mobile/shared/paged_list.dart';
import 'package:memo_places_mobile/toasts.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// A conversation: the opening post, its replies and a field to write one.
class ThreadPage extends StatefulWidget {
  final int threadId;
  final String placeName;

  const ThreadPage({
    super.key,
    required this.threadId,
    required this.placeName,
  });

  @override
  State<ThreadPage> createState() => _ThreadPageState();
}

class _ThreadPageState extends State<ThreadPage> with ForumMember<ThreadPage> {
  late final ForumRepository _forum = context.read<ForumRepository>();
  late final PagedList<ForumReply> _replies = PagedList(
    pageSize: ForumRepository.pageSize,
    idOf: (reply) => reply.id,
    fetch: (skip, _) =>
        _forum.replies(widget.threadId, sort: _sort, skip: skip),
  );
  final ScrollController _scroll = ScrollController();
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  final GlobalKey _editedKey = GlobalKey();

  ReplySort _sort = ReplySort.oldest;
  ForumThread? _thread;
  Object? _error;

  ForumReply? _edited;

  /// The reply being written when an edit began.
  String _draft = '';
  bool _sending = false;

  /// Entries with a like on its way: taps can't race each other.
  final Set<(Type, int)> _liking = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _replies.dispose();
    _scroll.dispose();
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() => (_loadThread(), _replies.reload()).wait;

  Future<void> _refresh() async {
    loadSession();
    await _load();
    final error = _error;
    if (mounted && error != null && _thread != null) {
      showErrorToast(errorMessage(error));
    }
  }

  Future<void> _loadThread() async {
    try {
      final thread = await _forum.thread(widget.threadId);
      if (!mounted) return;
      setState(() {
        _thread = thread;
        _error = null;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      final gone = error is ApiException && error.statusCode == 404;
      setState(() {
        if (gone) _thread = null;
        _error = gone ? ApiException(LocaleKeys.thread_gone.tr(), 404) : error;
      });
    }
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  @override
  void onSignedIn() {
    _loadThread();
    _replies.reload(keepLength: true);
  }

  void _show(ForumEntry entry) {
    switch (entry) {
      case ForumThread():
        setState(() => _thread = entry);
      case ForumReply():
        _replies.replace(entry);
    }
  }

  ForumReply? _reply(int id) =>
      _replies.items.where((reply) => reply.id == id).firstOrNull;

  /// Changes only the like of [entry] as it is on the screen now: it can have
  /// been loaded again since the tap.
  void _showLiked(ForumEntry entry, bool liked) {
    final current = switch (entry) {
      ForumThread() => _thread,
      ForumReply(:final id) => _reply(id),
    };
    if (current == null || current.liked == liked) return;
    final likes = current.likes + (liked ? 1 : -1);
    _show(switch (current) {
      ForumThread() => current.copyWith(liked: liked, likes: likes),
      ForumReply() => current.copyWith(liked: liked, likes: likes),
    });
  }

  /// Changes at once and goes back when the server refuses.
  Future<void> _like(ForumEntry entry) async {
    // Whether a guest likes it already is known only after they sign in.
    if (isGuest) return signIn();
    final key = (entry.runtimeType, entry.id);
    if (!_liking.add(key)) return;
    final liked = !entry.liked;
    _showLiked(entry, liked);
    final done = await attempt(() => _forum.setLiked(entry, liked));
    if (!mounted) return;
    _liking.remove(key);
    _showLiked(entry, done ? liked : !liked);
  }

  Future<void> _editThread(ForumThread thread) async {
    final saved = await Navigator.push(
      context,
      forumRoute<bool>(
        ThreadForm.edit(thread: thread, placeName: widget.placeName),
      ),
    );
    if (!mounted) return;
    loadSession();
    if (saved ?? false) _loadThread();
  }

  Future<void> _deleteThread(ForumThread thread) async {
    final confirmed = await confirmRemoval(
      context,
      title: LocaleKeys.delete_thread_title.tr(),
      name: thread.title,
      message: LocaleKeys.delete_thread_info.tr(),
      action: LocaleKeys.delete.tr(),
    );
    if (!confirmed || !mounted) return;
    final deleted = await attempt(
      () => _forum.deleteThread(thread.id),
      blocking: true,
    );
    if (!deleted || !mounted) return;
    showSuccessToast(LocaleKeys.thread_deleted.tr());
    Navigator.pop(context);
  }

  /// Starts the reply with the name of the person it is for.
  void _answer(ForumReply reply) {
    if (isGuest) {
      signIn();
      return;
    }
    // The field still holds what is being sent.
    if (_sending) return;
    if (_edited != null) _endEdit();
    final name = reply.authorName;
    final mention = name == null ? '' : '@$name ';
    final fits = mention.length + _text.text.length <= ForumRepository.maxReply;
    if (fits && !_text.text.startsWith(mention)) {
      _setText('$mention${_text.text}');
    }
    _focus.requestFocus();
  }

  void _setText(String text) => _text.value = TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(offset: text.length),
  );

  void _edit(ForumReply reply) {
    if (_sending) return;
    if (_edited == null) _draft = _text.text;
    setState(() => _edited = reply);
    _setText(reply.content);
    _focus.requestFocus();
    // At the top, so that the keyboard doesn't cover it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _editedKey.currentContext;
      if (row == null) return;
      Scrollable.ensureVisible(
        row,
        duration: const Duration(milliseconds: 250),
      );
    });
  }

  void _cancelEdit() {
    if (!_sending) _endEdit();
  }

  void _endEdit() {
    setState(() => _edited = null);
    _setText(_draft);
    _draft = '';
  }

  Future<void> _send() async {
    final content = _text.text.trim();
    if (content.isEmpty || _sending) return;
    setState(() => _sending = true);
    final edited = _edited;
    final sent = await attempt(
      () => edited == null
          ? _forum.addReply(widget.threadId, content)
          : _forum.updateReply(edited.id, content),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (!sent) return;
    _focus.unfocus();
    if (edited != null) {
      _endEdit();
      // The likes can have changed meanwhile.
      final current = _reply(edited.id);
      if (current != null) _replies.replace(current.copyWith(content: content));
      return;
    }
    _text.clear();
    _loadThread();
    await _showSent();
  }

  /// The new reply is the last one of the oldest first. When there are more
  /// pages before it, the newest first show it without loading them all.
  Future<void> _showSent() async {
    final atEnd =
        _sort == ReplySort.oldest && _replies.loaded && !_replies.hasMore;
    if (atEnd) {
      // All again: replies deleted by others have moved the end.
      await _replies.reload(keepLength: true);
      // It can be the first one of a new page.
      if (mounted) await _replies.loadMore();
    } else {
      setState(() => _sort = ReplySort.newest);
      await _replies.reload(changed: true);
    }
    if (!mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        atEnd ? _scroll.position.maxScrollExtent : 0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _deleteReply(ForumReply reply) async {
    if (_sending) return;
    final confirmed = await confirmRemoval(
      context,
      title: LocaleKeys.delete_reply_title.tr(),
      message: LocaleKeys.cannot_undo.tr(),
      action: LocaleKeys.delete.tr(),
    );
    if (!confirmed || !mounted) return;
    final deleted = await attempt(
      () => _forum.deleteReply(reply.id),
      blocking: true,
    );
    if (!deleted || !mounted) return;
    showSuccessToast(LocaleKeys.reply_deleted.tr());
    if (_edited?.id == reply.id) _endEdit();
    _replies.remove(reply);
    final thread = _thread;
    if (thread != null) _show(thread.copyWith(replies: thread.replies - 1));
  }

  @override
  Widget build(BuildContext context) {
    final thread = _thread;
    return AppPage(
      title: LocaleKeys.thread.tr(),
      action: thread == null
          ? null
          : isGuest
          ? OutlinedButton(
              onPressed: signIn,
              child: Text(LocaleKeys.sign_in_to_reply.tr()),
            )
          : ReplyComposer(
              controller: _text,
              focusNode: _focus,
              editing: _edited != null,
              sending: _sending,
              onSend: _send,
              onCancelEdit: _cancelEdit,
            ),
      body: thread == null
          ? _error == null
                ? const Center(child: CircularProgressIndicator())
                : LoadError(error: _error, onRetry: _retry)
          : RefreshIndicator(
              onRefresh: _refresh,
              child: ListenableBuilder(
                listenable: _replies,
                builder: (context, _) => _content(context, thread),
              ),
            ),
    );
  }

  Widget _content(BuildContext context, ForumThread thread) {
    final replies = _replies.items;
    return CustomScrollView(
      controller: _scroll,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.only(right: 8),
                    minimumSize: const Size(0, 40),
                  ),
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.place_outlined),
                  label: Text(
                    widget.placeName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                _Post(
                  thread: thread,
                  onLike: () => _like(thread),
                  menu: thread.isBy(userId)
                      ? EntryMenu(
                          onEdit: () => _editThread(thread),
                          onDelete: () => _deleteThread(thread),
                        )
                      : null,
                ),
                const SizedBox(height: 8),
                SortHeader<ReplySort>(
                  title: LocaleKeys.forum_replies.plural(thread.replies),
                  selected: _sort,
                  options: {
                    ReplySort.oldest: LocaleKeys.sort_oldest.tr(),
                    ReplySort.newest: LocaleKeys.sort_newest.tr(),
                    ReplySort.popular: LocaleKeys.sort_popular.tr(),
                  },
                  onChanged: (sort) {
                    setState(() => _sort = sort);
                    _replies.reload(changed: true);
                  },
                ),
                const SizedBox(height: 8),
                if (replies.isEmpty && _replies.loading)
                  const Center(child: CircularProgressIndicator()),
              ],
            ),
          ),
        ),
        if (replies.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverOpacity(
              opacity: _replies.reloading ? 0.55 : 1,
              sliver: SliverCardList(
                count: replies.length,
                itemBuilder: (_, index, corners) {
                  final reply = replies[index];
                  final edited = reply.id == _edited?.id;
                  return _ReplyRow(
                    key: edited ? _editedKey : ValueKey(reply.id),
                    reply: reply,
                    byThreadAuthor: reply.isBy(thread.authorId),
                    corners: corners,
                    highlighted: edited,
                    onLike: () => _like(reply),
                    onAnswer: () => _answer(reply),
                    menu: reply.isBy(userId)
                        ? EntryMenu(
                            onEdit: () => _edit(reply),
                            onDelete: () => _deleteReply(reply),
                          )
                        : null,
                  );
                },
              ),
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.only(bottom: 20),
          sliver: SliverPagedFooter(_replies),
        ),
      ],
    );
  }
}

class _Post extends StatelessWidget {
  final ForumThread thread;
  final VoidCallback onLike;
  final Widget? menu;

  const _Post({required this.thread, required this.onLike, this.menu});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              UserAvatar(userId: thread.authorId, name: thread.authorName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      authorName(thread),
                      style: textTheme.bodyMedium!.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      formatAgo(context, thread.createdAt),
                      style: metaStyle(context),
                    ),
                  ],
                ),
              ),
              ?menu,
            ],
          ),
          const SizedBox(height: 12),
          Text(thread.title, style: textTheme.titleLarge),
          const SizedBox(height: 6),
          SelectableText(
            thread.content,
            style: textTheme.bodyMedium!.copyWith(fontSize: 15, height: 1.5),
          ),
          const Divider(height: 20),
          Transform.translate(
            // The padding of the button lies outside the text column.
            offset: const Offset(-8, -4),
            child: Wrap(
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                LikeButton(thread, label: true, onPressed: onLike),
                IconCount(
                  icon: Icons.chat_bubble_outline,
                  count: thread.replies,
                  semantics: LocaleKeys.forum_replies.plural(thread.replies),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReplyRow extends StatelessWidget {
  final ForumReply reply;
  final bool byThreadAuthor;
  final BorderRadius corners;
  final bool highlighted;
  final VoidCallback onLike;
  final VoidCallback onAnswer;
  final Widget? menu;

  const _ReplyRow({
    super.key,
    required this.reply,
    required this.byThreadAuthor,
    required this.corners,
    required this.highlighted,
    required this.onLike,
    required this.onAnswer,
    this.menu,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.primary.withValues(alpha: highlighted ? 0.08 : 0),
      borderRadius: corners,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: UserAvatar(
                userId: reply.authorId,
                name: reply.authorName,
                size: 30,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: menu == null ? 28 : 40,
                          ),
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            runAlignment: WrapAlignment.center,
                            children: [
                              Text(
                                authorName(reply),
                                style: metaStyle(context).copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (byThreadAuthor)
                                TintedLabel(
                                  LocaleKeys.badge_author.tr(),
                                  background: scheme.onSurface.withValues(
                                    alpha: 0.08,
                                  ),
                                  color: scheme.onSurfaceVariant,
                                ),
                              if (reply.authorIsModerator)
                                TintedLabel(
                                  LocaleKeys.badge_moderator.tr(),
                                  background: scheme.tertiary.withValues(
                                    alpha: 0.28,
                                  ),
                                  color: scheme.onSurface,
                                ),
                              Text(
                                '· ${formatAgo(context, reply.createdAt)}',
                                style: metaStyle(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                      ?menu,
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SelectableText(
                      reply.content,
                      style: textTheme.bodyMedium!.copyWith(
                        fontSize: 14.5,
                        height: 1.5,
                      ),
                    ),
                  ),
                  Transform.translate(
                    offset: const Offset(-8, 0),
                    child: Wrap(
                      spacing: 4,
                      children: [
                        LikeButton(reply, onPressed: onLike),
                        EntryAction(
                          label: LocaleKeys.reply.tr(),
                          onPressed: onAnswer,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
