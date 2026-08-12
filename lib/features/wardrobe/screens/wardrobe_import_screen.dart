import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/editorial_ui.dart';
import '../../../models/clothing_item.dart';
import '../../../models/wardrobe_import_draft.dart';
import '../../../services/analytics_service.dart';
import '../../../services/color_service.dart';
import '../../../services/database_service.dart';
import '../../studio/domain/studio_slot.dart';
import '../application/wardrobe_import_controller.dart';
import 'home_screen.dart';
import 'item_review_screen.dart';
import 'rapid_capture_screen.dart';

class WardrobeImportScreen extends ConsumerStatefulWidget {
  final String entryPoint;
  final bool firstRun;

  const WardrobeImportScreen({
    super.key,
    this.entryPoint = 'wardrobe',
    this.firstRun = false,
  });

  @override
  ConsumerState<WardrobeImportScreen> createState() =>
      _WardrobeImportScreenState();
}

class _WardrobeImportScreenState extends ConsumerState<WardrobeImportScreen> {
  final ImagePicker _picker = ImagePicker();
  late final WardrobeImportArgs _args;

  @override
  void initState() {
    super.initState();
    _args = (entryPoint: widget.entryPoint, firstRun: widget.firstRun);
    Future.microtask(
      () => ref
          .read(wardrobeImportControllerProvider(_args).notifier)
          .initialize(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(wardrobeImportControllerProvider(_args));
    if (!state.initialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return PopScope(
      canPop: !state.hasPendingItems,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close',
            onPressed: _confirmLeave,
            icon: const Icon(Icons.close),
          ),
          title: Text(
            state.items.isEmpty ? 'Add your pieces' : 'Review pieces',
          ),
          actions: [
            if (state.hasPendingItems)
              TextButton(
                onPressed: _confirmDiscard,
                child: const Text('Discard'),
              ),
          ],
        ),
        body: SafeArea(
          child: state.items.isEmpty ? _buildPrimer() : _buildReview(state),
        ),
      ),
    );
  }

  Widget _buildPrimer() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
      children: [
        const EditorialHeader(
          eyebrow: 'START SMALL',
          title: 'A few favourites are enough.',
          subtitle:
              'Start with pieces you reach for often. One photo per piece—you can add the rest anytime.',
        ),
        const SizedBox(height: 12),
        PaperCard(
          padding: const EdgeInsets.all(18),
          child: AspectRatio(
            aspectRatio: 1.25,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: context.colors.surfaceLight,
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                ),
                Center(
                  child: Transform.rotate(
                    angle: -.04,
                    child: Container(
                      width: 138,
                      height: 178,
                      decoration: BoxDecoration(
                        color: AppColors.moss.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.checkroom,
                        size: 72,
                        color: AppColors.moss,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Text(
                    'Lay it flat or hang it up · use a plain, contrasting background',
                    textAlign: TextAlign.center,
                    style: AppTypography.labelMedium.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 56,
          child: ElevatedButton.icon(
            onPressed: _takePhotos,
            icon: const Icon(Icons.camera_alt_outlined),
            label: const Text('Take photos'),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 54,
          child: OutlinedButton.icon(
            onPressed: _choosePhotos,
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Choose photos'),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.phone_iphone, size: 16, color: AppColors.moss),
            const SizedBox(width: 7),
            Text(
              'Category and colour are analysed on this phone.',
              style: AppTypography.bodySmall.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildReview(WardrobeImportState state) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.isProcessing
                          ? 'Looking at your pieces…'
                          : '${state.items.length} ${state.items.length == 1 ? 'piece' : 'pieces'} ready to review',
                      style: AppTypography.titleLarge,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      state.unresolvedCount > 0
                          ? 'Choose a category for ${state.unresolvedCount} before adding.'
                          : 'Suggestions are editable. Optional details can wait.',
                      style: AppTypography.bodySmall.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: state.allReadySelected
                    ? 'Deselect all ready pieces'
                    : 'Select all ready pieces',
                onPressed: () => ref
                    .read(wardrobeImportControllerProvider(_args).notifier)
                    .setAllReadySelected(!state.allReadySelected),
                icon: Icon(
                  state.allReadySelected
                      ? Icons.deselect_outlined
                      : Icons.select_all_outlined,
                ),
              ),
              IconButton(
                tooltip: 'Add more photos',
                onPressed: state.items.length >= 15 ? null : _showAddMore,
                icon: const Icon(Icons.add_photo_alternate_outlined),
              ),
            ],
          ),
        ),
        if (state.isProcessing) const LinearProgressIndicator(minHeight: 2),
        if (state.message != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Text(
              state.message!,
              style: AppTypography.bodySmall.copyWith(color: AppColors.error),
            ),
          ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: .70,
            ),
            itemCount: state.items.length,
            itemBuilder: (_, index) => _ImportItemCard(
              item: state.items[index],
              onEdit: () => _editItem(state.items[index]),
              onToggle: () => ref
                  .read(wardrobeImportControllerProvider(_args).notifier)
                  .toggleSelected(state.items[index].id),
              onRemove: () => _removeItem(state.items[index]),
              onRetry: () => ref
                  .read(wardrobeImportControllerProvider(_args).notifier)
                  .retry(state.items[index].id),
            ),
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            12 + MediaQuery.paddingOf(context).bottom,
          ),
          decoration: BoxDecoration(
            color: context.colors.surface,
            border: Border(
              top: BorderSide(color: context.colors.surfaceBorder),
            ),
          ),
          child: SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: state.selectedReadyCount == 0 || state.isCommitting
                  ? null
                  : _commit,
              child: state.isCommitting
                  ? const SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      state.selectedReadyCount == 0
                          ? 'Choose pieces to add'
                          : 'Add ${state.selectedReadyCount} ${state.selectedReadyCount == 1 ? 'piece' : 'pieces'}',
                    ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _choosePhotos() async {
    try {
      final photos = await _picker.pickMultiImage(
        limit: 15,
        maxWidth: AppConstants.maxImageWidth,
        maxHeight: AppConstants.maxImageHeight,
        imageQuality: AppConstants.imageQuality,
        requestFullMetadata: false,
      );
      if (photos.isEmpty || !mounted) return;
      await ref
          .read(wardrobeImportControllerProvider(_args).notifier)
          .addFiles(photos, source: 'gallery');
    } catch (_) {
      if (mounted) {
        context.showSnackBarNow(
          const SnackBar(
            content: Text('Could not open your photos. Try again.'),
          ),
        );
      }
    }
  }

  Future<void> _takePhotos() async {
    final continueToCamera =
        await showModalBottomSheet<bool>(
          context: context,
          backgroundColor: context.colors.surface,
          builder: (context) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Camera access', style: AppTypography.editorialMedium),
                  const SizedBox(height: 10),
                  Text(
                    'OOTD uses the camera only while you photograph garments. Analysis stays on this phone.',
                    style: AppTypography.bodyLarge.copyWith(
                      color: context.colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Continue to camera'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ) ??
        false;
    if (!continueToCamera || !mounted) return;
    final captures = await Navigator.push<List<XFile>>(
      context,
      MaterialPageRoute(builder: (_) => const RapidCaptureScreen()),
    );
    if (captures == null || captures.isEmpty || !mounted) return;
    await ref
        .read(wardrobeImportControllerProvider(_args).notifier)
        .addFiles(captures, source: 'camera');
  }

  Future<void> _showAddMore() async {
    final source = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.colors.surface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Take more photos'),
                onTap: () => Navigator.pop(context, 'camera'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose more photos'),
                onTap: () => Navigator.pop(context, 'gallery'),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == 'camera') await _takePhotos();
    if (source == 'gallery') await _choosePhotos();
  }

  Future<void> _editItem(WardrobeImportItemDraft item) async {
    if (item.status == WardrobeImportStatus.analyzing ||
        item.status == WardrobeImportStatus.queued) {
      return;
    }
    if (item.status == WardrobeImportStatus.failed) {
      await ref
          .read(wardrobeImportControllerProvider(_args).notifier)
          .retry(item.id);
      return;
    }
    final category = item.categoryIndex == null
        ? null
        : ClothingCategory.values.elementAtOrNull(item.categoryIndex!);
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      builder: (context) => _QuickCategorySheet(
        selected: category,
        color: item.dominantColor,
        onSelected: (selected) => Navigator.pop(context, selected.name),
      ),
    );
    if (action == null || !mounted) return;
    if (action == 'more_details') {
      await _openFullEditor(item, category);
      return;
    }
    final selected = ClothingCategory.values
        .where((candidate) => candidate.name == action)
        .firstOrNull;
    if (selected != null) {
      await ref
          .read(wardrobeImportControllerProvider(_args).notifier)
          .chooseCategory(item.id, selected);
    }
  }

  Future<void> _openFullEditor(
    WardrobeImportItemDraft item,
    ClothingCategory? category,
  ) async {
    if (category == null) {
      context.showSnackBarNow(
        const SnackBar(content: Text('Choose a category first.')),
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ItemReviewScreen(
          imagePath: item.imagePath,
          suggestedCategory: category,
          suggestedColor: item.dominantColor,
          initialMaterial: item.materialIndex == null
              ? null
              : ClothingMaterial.values.elementAtOrNull(item.materialIndex!),
          initialFit: item.fitIndex == null
              ? null
              : FitType.values.elementAtOrNull(item.fitIndex!),
          initialStyle: item.styleIndex == null
              ? null
              : StyleType.values.elementAtOrNull(item.styleIndex!),
          initialPattern: item.patternIndex == null
              ? null
              : Pattern.values.elementAtOrNull(item.patternIndex!),
          initialSeasons: item.seasonIndices
              .map(Season.values.elementAtOrNull)
              .whereType<Season>()
              .toList(),
          initialBrand: item.brand,
          initialNotes: item.notes,
          onApply: (edited) {
            unawaited(
              ref
                  .read(wardrobeImportControllerProvider(_args).notifier)
                  .updateDetails(
                    id: item.id,
                    imagePath: edited.imagePath,
                    category: edited.category,
                    dominantColor: edited.dominantColor,
                    colors: edited.colors,
                    material: edited.material,
                    fit: edited.fit,
                    style: edited.style,
                    pattern: edited.pattern,
                    seasons: edited.seasons,
                    brand: edited.brand,
                    notes: edited.notes,
                  ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _removeItem(WardrobeImportItemDraft item) async {
    final remove =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Remove this photo?'),
            content: const Text('It will not be added to your wardrobe.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Remove'),
              ),
            ],
          ),
        ) ??
        false;
    if (!remove || !mounted) return;
    await ref
        .read(wardrobeImportControllerProvider(_args).notifier)
        .remove(item.id);
  }

  Future<void> _commit() async {
    final saved = await ref
        .read(wardrobeImportControllerProvider(_args).notifier)
        .commitSelected();
    if (saved.isEmpty || !mounted) return;
    final wardrobe = DatabaseService.getAvailableItems();
    final canCompose = _canCompose(wardrobe);
    await AnalyticsService.trackFirstLookPrompted(canCompose: canCompose);
    if (!mounted) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: context.colors.surface,
      builder: (context) => _ImportSuccessSheet(
        count: saved.length,
        canCompose: canCompose,
        missingLabel: _missingBaseLabel(wardrobe),
      ),
    );
    if (!mounted) return;
    if (action == 'make_look') {
      await AnalyticsService.trackFirstLookStarted();
      if (!mounted) return;
      final anchor = saved.where((item) {
        final slot = StudioSlot.forCategory(item.category);
        return slot == StudioSlot.upperBody ||
            slot == StudioSlot.lowerBody ||
            slot == StudioSlot.onePiece;
      }).firstOrNull;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) =>
              HomeScreen(initialTab: 1, initialStudioAnchorItemId: anchor?.id),
        ),
        (_) => false,
      );
      return;
    }
    if (action == 'wardrobe') {
      if (widget.firstRun) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (_) => false,
        );
      } else {
        Navigator.pop(context, true);
      }
    }
  }

  bool _canCompose(List<ClothingItem> items) {
    final slots = items
        .map((item) => StudioSlot.forCategory(item.category))
        .whereType<StudioSlot>()
        .toSet();
    return slots.contains(StudioSlot.onePiece) ||
        (slots.contains(StudioSlot.upperBody) &&
            slots.contains(StudioSlot.lowerBody));
  }

  String _missingBaseLabel(List<ClothingItem> items) {
    final slots = items
        .map((item) => StudioSlot.forCategory(item.category))
        .whereType<StudioSlot>()
        .toSet();
    if (slots.contains(StudioSlot.upperBody) &&
        !slots.contains(StudioSlot.lowerBody)) {
      return 'Add a bottom';
    }
    if (slots.contains(StudioSlot.lowerBody) &&
        !slots.contains(StudioSlot.upperBody)) {
      return 'Add a top';
    }
    return 'Add a top, bottom or one-piece';
  }

  Future<void> _confirmLeave() async {
    final state = ref.read(wardrobeImportControllerProvider(_args));
    if (!state.hasPendingItems) {
      Navigator.pop(context);
      return;
    }
    final leave =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Continue later?'),
            content: const Text(
              'Your photos and progress are saved on this phone. You can resume from Add Items.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep reviewing'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Continue later'),
              ),
            ],
          ),
        ) ??
        false;
    if (leave && mounted) Navigator.pop(context);
  }

  Future<void> _confirmDiscard() async {
    final discard =
        await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Discard this import?'),
            content: const Text(
              'The pending photos and edits will be removed.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Discard'),
              ),
            ],
          ),
        ) ??
        false;
    if (!discard || !mounted) return;
    await ref.read(wardrobeImportControllerProvider(_args).notifier).discard();
  }
}

class _ImportItemCard extends StatelessWidget {
  final WardrobeImportItemDraft item;
  final VoidCallback onEdit;
  final VoidCallback onToggle;
  final VoidCallback onRemove;
  final VoidCallback onRetry;

  const _ImportItemCard({
    required this.item,
    required this.onEdit,
    required this.onToggle,
    required this.onRemove,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final category = item.categoryIndex == null
        ? null
        : ClothingCategory.values.elementAtOrNull(item.categoryIndex!);
    final busy =
        item.status == WardrobeImportStatus.queued ||
        item.status == WardrobeImportStatus.analyzing;
    final failed = item.status == WardrobeImportStatus.failed;
    return Material(
      color: context.colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: item.selected ? AppColors.moss : context.colors.surfaceBorder,
          width: item.selected ? 2 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: failed ? onRetry : onEdit,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Image.file(
                    File(item.imagePath),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const Center(child: Icon(Icons.broken_image_outlined)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        busy
                            ? 'Analysing…'
                            : failed
                            ? 'Try analysis again'
                            : category?.label ?? 'Choose category',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.labelLarge.copyWith(
                          color: category == null && !busy
                              ? AppColors.coral
                              : context.colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.dominantColor == null
                            ? 'Tap to review'
                            : ColorService.safeColorName(item.dominantColor),
                        style: AppTypography.bodySmall.copyWith(
                          color: context.colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned(
              left: 8,
              top: 8,
              child: GestureDetector(
                onTap: onToggle,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: item.selected
                        ? AppColors.moss
                        : Colors.black.withValues(alpha: .48),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    item.selected ? Icons.check : Icons.circle_outlined,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
              ),
            ),
            Positioned(
              right: 4,
              top: 4,
              child: IconButton.filledTonal(
                tooltip: 'Remove photo',
                onPressed: onRemove,
                icon: const Icon(Icons.close, size: 17),
              ),
            ),
            if (busy)
              const Positioned.fill(
                child: ColoredBox(
                  color: Color(0x66000000),
                  child: Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickCategorySheet extends StatelessWidget {
  final ClothingCategory? selected;
  final String? color;
  final ValueChanged<ClothingCategory> onSelected;

  const _QuickCategorySheet({
    required this.selected,
    required this.color,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Text(
                'What kind of piece is it?',
                style: AppTypography.editorialMedium,
              ),
            ),
            if (color != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Colour suggestion: ${ColorService.safeColorName(color)}',
                  style: AppTypography.bodySmall.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: ClothingCategory.values
                      .map(
                        (category) => ChoiceChip(
                          label: Text(category.label),
                          selected: selected == category,
                          onSelected: (_) => onSelected(category),
                        ),
                      )
                      .toList(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 18),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: selected == null
                      ? null
                      : () => Navigator.pop(context, 'more_details'),
                  child: const Text('More details and crop'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportSuccessSheet extends StatelessWidget {
  final int count;
  final bool canCompose;
  final String missingLabel;

  const _ImportSuccessSheet({
    required this.count,
    required this.canCompose,
    required this.missingLabel,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(
                color: AppColors.butter,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.checkroom, size: 34),
            ),
            const SizedBox(height: 18),
            Text(
              '$count ${count == 1 ? 'piece is' : 'pieces are'} in your wardrobe.',
              textAlign: TextAlign.center,
              style: AppTypography.editorialMedium,
            ),
            const SizedBox(height: 8),
            Text(
              canCompose
                  ? 'You already have enough to start playing.'
                  : 'You are one step closer to your first look.',
              textAlign: TextAlign.center,
              style: AppTypography.bodyLarge.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(
                  context,
                  canCompose ? 'make_look' : 'add_more',
                ),
                child: Text(canCompose ? 'Make my first look' : missingLabel),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context, 'wardrobe'),
              child: const Text('See my wardrobe'),
            ),
          ],
        ),
      ),
    );
  }
}
