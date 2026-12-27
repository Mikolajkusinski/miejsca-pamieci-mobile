import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:memo_places_mobile/map/map_selection.dart';
import 'package:memo_places_mobile/map/memory_detail_content.dart';
import 'package:memo_places_mobile/map/photo_carousel.dart';
import 'package:memo_places_mobile/services/api_exception.dart';
import 'package:memo_places_mobile/services/places_repository.dart';
import 'package:memo_places_mobile/services/trails_repository.dart';
import 'package:memo_places_mobile/shared/glass.dart';
import 'package:memo_places_mobile/translations/locale_keys.g.dart';
import 'package:provider/provider.dart';

/// Bottom sheet with the selected place or trail. It opens over the lower part
/// of the map, grows up to the height of its content and closes when dragged
/// down.
class MemorySheet extends StatefulWidget {
  /// Share of the sheet's area it takes when it opens.
  static const double openSize = 0.64;

  final MapSelection selection;
  final LatLng? userPosition;
  final VoidCallback onClose;

  /// Called with the whole route of a trail; the list has a simplified one.
  final ValueChanged<List<LatLng>>? onRoute;

  /// Opens the conversations about the place.
  final VoidCallback? onForum;

  const MemorySheet({
    super.key,
    required this.selection,
    required this.onClose,
    this.userPosition,
    this.onRoute,
    this.onForum,
  });

  @override
  State<MemorySheet> createState() => _MemorySheetState();
}

class _MemorySheetState extends State<MemorySheet> {
  MemoryDetail? _detail;
  Object? _error;
  double? _contentHeight;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final detail = await _fetch();
      if (!mounted) return;
      setState(() => _detail = detail);
      if (detail.isTrail) widget.onRoute?.call(detail.points);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  Future<MemoryDetail> _fetch() async {
    switch (widget.selection) {
      case SelectedPlace(:final place):
        final full = await context.read<PlacesRepository>().getById(place.id);
        return MemoryDetail.fromPlace(full);
      case SelectedTrail(:final trail):
        final full = await context.read<TrailsRepository>().getById(trail.id);
        return MemoryDetail.fromTrail(full);
    }
  }

  void _onContentSize(Size size) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && size.height != _contentHeight) {
        setState(() => _contentHeight = size.height);
      }
    });
  }

  bool _onDrag(DraggableScrollableNotification notification) {
    if (notification.extent < 0.03 && !_closing) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onClose());
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final max = math
          .min(1.0, (_contentHeight ?? 160) / constraints.maxHeight)
          .toDouble();
      final open = math.min(max, MemorySheet.openSize);
      return NotificationListener<DraggableScrollableNotification>(
        onNotification: _onDrag,
        child: DraggableScrollableSheet(
          // The opening size of an existing sheet can't change, so a new
          // content height starts a new one.
          key: ValueKey(open),
          initialChildSize: open,
          minChildSize: 0,
          maxChildSize: max,
          snap: true,
          snapSizes: [if (open < max) open],
          builder: (context, scrollController) =>
              _surface(context, scrollController),
        ),
      );
    },
  );

  Widget _surface(BuildContext context, ScrollController scrollController) {
    final scheme = Theme.of(context).colorScheme;
    final onPhoto = _detail?.images.isNotEmpty ?? false;
    return Glass(
      alpha: 0.95,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: SingleChildScrollView(
        controller: scrollController,
        physics: const ClampingScrollPhysics(),
        child: _MeasureSize(
          onChange: _onContentSize,
          child: Stack(
            children: [
              Padding(
                padding: EdgeInsets.only(
                  top: onPhoto ? 0 : 10,
                  bottom: MediaQuery.viewPaddingOf(context).bottom,
                ),
                child: _content(context),
              ),
              Positioned(
                top: 8,
                left: 0,
                right: 0,
                child: Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: ShapeDecoration(
                      color: onPhoto
                          ? scheme.surface
                          : scheme.onSurfaceVariant.withValues(alpha: 0.55),
                      shape: const StadiumBorder(),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                right: 12,
                child: PhotoButton(
                  icon: Icons.close,
                  label: LocaleKeys.close.tr(),
                  onPressed: widget.onClose,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context) {
    final detail = _detail;
    if (detail != null) {
      return MemoryDetailContent(
        detail: detail,
        title: widget.selection.title,
        userPosition: widget.userPosition,
        onForum: widget.onForum,
      );
    }
    final error = _error;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 44, bottom: 16),
            child: Text(
              widget.selection.title,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          if (error == null)
            const Center(child: CircularProgressIndicator())
          else ...[
            Text(
              error is ApiException
                  ? error.message
                  : LocaleKeys.alert_error.tr(),
              textAlign: TextAlign.center,
            ),
            TextButton(
              onPressed: () {
                setState(() => _error = null);
                _load();
              },
              child: Text(LocaleKeys.refresh.tr()),
            ),
          ],
        ],
      ),
    );
  }
}

/// Reports the laid out size of [child].
class _MeasureSize extends SingleChildRenderObjectWidget {
  final ValueChanged<Size> onChange;

  const _MeasureSize({required this.onChange, required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onChange);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureSize renderObject,
  ) => renderObject.onChange = onChange;
}

class _RenderMeasureSize extends RenderProxyBox {
  ValueChanged<Size> onChange;
  Size? _last;

  _RenderMeasureSize(this.onChange);

  @override
  void performLayout() {
    super.performLayout();
    if (size != _last) onChange(_last = size);
  }
}
