import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/editorial_ui.dart';
import '../../../models/clothing_item.dart';
import '../../../services/analytics_service.dart';
import '../../../services/database_service.dart';
import '../../../services/llm_outfit_service.dart';
import '../../../services/style_assistant_service.dart';
import '../../../services/style_preference_service.dart';
import '../application/studio_controller.dart';
import '../domain/studio_slot.dart';

class StudioScreen extends ConsumerStatefulWidget {
  final bool openHelpMeDecide;
  final String? initialAnchorItemId;

  const StudioScreen({
    super.key,
    this.openHelpMeDecide = false,
    this.initialAnchorItemId,
  });

  @override
  ConsumerState<StudioScreen> createState() => _StudioScreenState();
}

class _StudioScreenState extends ConsumerState<StudioScreen> {
  final _nameController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialAnchorItemId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        final anchor = DatabaseService.getClothingItem(
          widget.initialAnchorItemId!,
        );
        if (anchor != null && mounted) {
          await ref
              .read(studioControllerProvider.notifier)
              .startFresh(anchor: anchor);
        }
      });
    }
    if (widget.openHelpMeDecide) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showHelpMeDecideNotice();
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(studioControllerProvider);
    return PopScope(
      canPop: true,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Close studio',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'OUTFIT STUDIO',
                style: AppTypography.labelMedium.copyWith(
                  color: AppColors.coral,
                  letterSpacing: 1.4,
                ),
              ),
              Text(
                state.items.isEmpty
                    ? 'New look'
                    : '${state.items.length} pieces',
                style: AppTypography.bodySmall.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Undo',
              onPressed: state.canUndo
                  ? ref.read(studioControllerProvider.notifier).undo
                  : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: 'Redo',
              onPressed: state.canRedo
                  ? ref.read(studioControllerProvider.notifier).redo
                  : null,
              icon: const Icon(Icons.redo),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              _IntentRow(
                state: state,
                onOccasion: _chooseOccasion,
                onTime: _chooseTime,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
                  child: _StudioCanvas(
                    state: state,
                    onEmptySlot: _openTray,
                    onItem: _showItemActions,
                  ),
                ),
              ),
              _AssistantBar(
                state: state,
                onSuggest: _suggestNext,
                onComplete: () => _requestAssistant(AssistantAction.complete),
                onExplain: () => _requestAssistant(AssistantAction.explain),
              ),
              _BottomActions(
                canSave: state.canSave,
                onAdd: () => _openTray(_nextUsefulSlot(state)),
                onSave: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openTray(StudioSlot slot) async {
    final items = DatabaseService.getAvailableItems()
        .where((item) => slot.accepts(item.category))
        .toList();
    final selected = await showModalBottomSheet<ClothingItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.background,
      builder: (_) => _GarmentTray(slot: slot, items: items),
    );
    if (selected == null || !mounted) return;

    final controller = ref.read(studioControllerProvider.notifier);
    final pinnedConflicts = controller.pinnedConflicts(slot);
    if (pinnedConflicts.isNotEmpty) {
      context.showSnackBarNow(
        const SnackBar(content: Text('Unpin the conflicting garment first.')),
      );
      return;
    }
    final occupiedConflicts = controller.occupiedConflicts(slot);
    var replace = occupiedConflicts.isEmpty;
    if (occupiedConflicts.isNotEmpty) {
      replace =
          await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Change the base of this look?'),
              content: Text(
                '${slot.label} conflicts with ${occupiedConflicts.map((s) => s.label.toLowerCase()).join(' and ')}. Replace it?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Keep it'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Replace'),
                ),
              ],
            ),
          ) ??
          false;
    }
    if (!replace) return;
    final previous = ref.read(studioControllerProvider).items[slot];
    final placed = controller.placeItem(selected, replaceConflicts: true);
    if (placed) {
      HapticFeedback.lightImpact();
      if (previous == null) {
        await AnalyticsService.trackStudioItemAdded(
          slot: slot.name,
          category: selected.category.label,
        );
      } else {
        await AnalyticsService.trackStudioItemSwapped(
          slot: slot.name,
          category: selected.category.label,
        );
      }
    }
  }

  Future<void> _showItemActions(StudioSlot slot) async {
    final state = ref.read(studioControllerProvider);
    final itemId = state.items[slot];
    final item = itemId == null
        ? null
        : DatabaseService.getClothingItem(itemId);
    if (item == null) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.colors.surface,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(bottom: 18),
                decoration: BoxDecoration(
                  color: context.colors.surfaceBorder,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              Text(item.category.label, style: AppTypography.editorialMedium),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  state.pinnedSlots.contains(slot)
                      ? Icons.push_pin
                      : Icons.push_pin_outlined,
                ),
                title: Text(
                  state.pinnedSlots.contains(slot)
                      ? 'Unpin'
                      : 'Keep this piece',
                ),
                onTap: () => Navigator.pop(context, 'pin'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.swap_horiz),
                title: const Text('Choose another'),
                onTap: () => Navigator.pop(context, 'replace'),
              ),
              if (!state.pinnedSlots.contains(slot))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.lightbulb_outline),
                  title: const Text('Ask stylist for a swap'),
                  onTap: () => Navigator.pop(context, 'ai_swap'),
                ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.remove_circle_outline),
                title: const Text('Remove from look'),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    final controller = ref.read(studioControllerProvider.notifier);
    switch (action) {
      case 'pin':
        controller.togglePin(slot);
        await AnalyticsService.trackStudioSlotPinned(
          slot: slot.name,
          pinned: !state.pinnedSlots.contains(slot),
        );
      case 'replace':
        await _openTray(slot);
      case 'ai_swap':
        await _requestAssistant(AssistantAction.swap, targetSlot: slot);
      case 'remove':
        controller.remove(slot);
        await AnalyticsService.trackStudioItemRemoved(
          slot: slot.name,
          category: item.category.label,
        );
    }
  }

  Future<void> _chooseOccasion() async {
    final selected = await showModalBottomSheet<OccasionType>(
      context: context,
      backgroundColor: context.colors.surface,
      builder: (context) => _EnumPicker<OccasionType>(
        title: 'Where are you going?',
        values: OccasionType.values,
        label: (value) => value.label,
      ),
    );
    if (selected != null) {
      ref.read(studioControllerProvider.notifier).setOccasion(selected);
    }
  }

  Future<void> _chooseTime() async {
    final selected = await showModalBottomSheet<TimeOfDayType>(
      context: context,
      backgroundColor: context.colors.surface,
      builder: (context) => _EnumPicker<TimeOfDayType>(
        title: 'When will you wear it?',
        values: TimeOfDayType.values,
        label: (value) => value.label,
      ),
    );
    if (selected != null) {
      ref.read(studioControllerProvider.notifier).setTimeOfDay(selected);
    }
  }

  Future<void> _save() async {
    final state = ref.read(studioControllerProvider);
    if (!state.canSave) return;
    _nameController.clear();
    final shouldSave = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.viewInsetsOf(context).bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Save this look', style: AppTypography.editorialMedium),
            const SizedBox(height: 8),
            Text(
              '${state.occasion.label} · ${state.timeOfDay.label}',
              style: AppTypography.bodyMedium.copyWith(
                color: context.colors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _nameController,
              autofocus: true,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Name (optional)',
                hintText: 'Sunday coffee, big meeting…',
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Save look'),
              ),
            ),
          ],
        ),
      ),
    );
    if (shouldSave != true || !mounted) return;
    final outfit = await ref
        .read(studioControllerProvider.notifier)
        .saveLook(name: _nameController.text);
    if (outfit == null || !mounted) return;
    await AnalyticsService.trackStudioOutfitSaved(
      creationMode: outfit.creationMode ?? 'manual',
      itemCount: outfit.itemIds.length,
      durationMs: DateTime.now().difference(state.createdAt).inMilliseconds,
      aiInteractionCount: outfit.aiInteractionCount ?? 0,
      acceptedSuggestionCount: outfit.acceptedSuggestionCount ?? 0,
    );
    HapticFeedback.mediumImpact();
    if (mounted) Navigator.pop(context, outfit);
  }

  StudioSlot _nextUsefulSlot(StudioState state) {
    if (!state.items.containsKey(StudioSlot.onePiece)) {
      if (!state.items.containsKey(StudioSlot.upperBody)) {
        return StudioSlot.upperBody;
      }
      if (!state.items.containsKey(StudioSlot.lowerBody)) {
        return StudioSlot.lowerBody;
      }
    }
    for (final slot in StudioSlot.values) {
      if (!state.items.containsKey(slot)) return slot;
    }
    return StudioSlot.accessory;
  }

  Future<void> _suggestNext() async {
    final state = ref.read(studioControllerProvider);
    await _requestAssistant(
      AssistantAction.suggestNext,
      targetSlot: _nextUsefulSlot(state),
    );
  }

  void _showHelpMeDecideNotice() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.colors.surface,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'A starting point, not the final word.',
              style: AppTypography.editorialMedium,
            ),
            const SizedBox(height: 12),
            Text(
              'Your stylist will suggest a look from your wardrobe. You’ll still edit every piece here in Studio.',
              style: AppTypography.bodyLarge.copyWith(
                color: context.colors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _helpMeDecide();
                },
                child: const Text('Show me a starting point'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _ensureCloudConsent() async {
    if (StyleAssistantService.hasCloudConsent) return true;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('A little help from the cloud'),
        content: const Text(
          'OOTD sends garment descriptions and this composition to the cloud stylist. Your clothing photos and body details stay on your device. Manual creation always works without this.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ask the stylist'),
          ),
        ],
      ),
    );
    if (accepted == true) {
      await StyleAssistantService.grantCloudConsent();
      return true;
    }
    return false;
  }

  Future<void> _requestAssistant(
    AssistantAction action, {
    StudioSlot? targetSlot,
  }) async {
    if (!await _ensureCloudConsent() || !mounted) return;
    final controller = ref.read(studioControllerProvider.notifier);
    controller.noteAiRequest();
    try {
      final result = await StyleAssistantService.request(
        action: action,
        studio: ref.read(studioControllerProvider),
        targetSlot: targetSlot,
      );
      if (!mounted) return;
      controller.endAiRequest();
      if (action == AssistantAction.explain) {
        await _showExplanation(result.proposals.first.explanation);
      } else {
        await _showProposals(action, result.proposals);
      }
    } catch (error) {
      controller.endAiRequest();
      if (!mounted) return;
      context.showSnackBarNow(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          action: SnackBarAction(
            label: 'Retry',
            onPressed: () => _requestAssistant(action, targetSlot: targetSlot),
          ),
        ),
      );
    }
  }

  Future<void> _showProposals(
    AssistantAction action,
    List<AssistantProposal> proposals,
  ) async {
    final controller = ref.read(studioControllerProvider.notifier);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.colors.surface,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Try one on your canvas',
                style: AppTypography.editorialMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Preview first. Nothing changes until you apply it.',
                style: AppTypography.bodyMedium.copyWith(
                  color: context.colors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              ...proposals.map(
                (proposal) => _ProposalCard(
                  proposal: proposal,
                  onPreview: () {
                    controller.previewAiChanges(proposal.changes);
                    Navigator.pop(sheetContext);
                    _confirmPreview(action, proposal);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmPreview(
    AssistantAction action,
    AssistantProposal proposal,
  ) async {
    final controller = ref.read(studioControllerProvider.notifier);
    final apply = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: context.colors.surface,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('How does that feel?', style: AppTypography.editorialMedium),
            const SizedBox(height: 10),
            Text(proposal.explanation, style: AppTypography.bodyLarge),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Try another'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
    final ids = proposal.changes.values;
    if (apply == true) {
      final existing = ref.read(studioControllerProvider).items.values;
      controller.applyAiChanges(proposal.changes);
      await StylePreferenceService.recordAccepted(ids, existing);
      await AnalyticsService.trackAssistantProposalAccepted(
        action: action.wireName,
        changeCount: proposal.changes.length,
      );
    } else {
      controller.clearAiPreview();
      await StylePreferenceService.recordRejected(ids);
      await AnalyticsService.trackAssistantProposalRejected(
        action: action.wireName,
        changeCount: proposal.changes.length,
      );
    }
  }

  Future<void> _showExplanation(String explanation) =>
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: context.colors.surface,
        builder: (context) => Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Why it works', style: AppTypography.editorialMedium),
              const SizedBox(height: 12),
              Text(
                explanation,
                style: AppTypography.bodyLarge.copyWith(height: 1.45),
              ),
            ],
          ),
        ),
      );

  Future<void> _helpMeDecide() async {
    if (!await _ensureCloudConsent() || !mounted) return;
    try {
      final studio = ref.read(studioControllerProvider);
      final results = await LLMOutfitService.generateOutfits(
        occasion: studio.occasion.label,
        timeOfDay: studio.timeOfDay.label,
        wardrobe: DatabaseService.getAvailableItems(),
      );
      if (!mounted) return;
      if (results.isEmpty) throw Exception('No complete starting point found');
      final selected = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        isScrollControlled: true,
        backgroundColor: context.colors.surface,
        builder: (context) => _GeneratedStartingPoints(results: results),
      );
      if (selected == null) return;
      await ref
          .read(studioControllerProvider.notifier)
          .loadGeneratedItems((selected['items'] as List).cast<ClothingItem>());
    } catch (error) {
      if (!mounted) return;
      context.showSnackBarNow(
        SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ),
      );
    }
  }
}

class _ProposalCard extends StatelessWidget {
  final AssistantProposal proposal;
  final VoidCallback onPreview;

  const _ProposalCard({required this.proposal, required this.onPreview});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PaperCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            ...proposal.changes.values
                .take(2)
                .map(
                  (id) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SizedBox(
                      width: 54,
                      height: 64,
                      child: _CanvasGarment(
                        itemId: id,
                        pinned: false,
                        preview: true,
                        onTap: onPreview,
                      ),
                    ),
                  ),
                ),
            Expanded(
              child: Text(
                proposal.explanation,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.bodyMedium,
              ),
            ),
            IconButton(
              tooltip: 'Preview this idea',
              onPressed: onPreview,
              icon: const Icon(Icons.arrow_forward),
            ),
          ],
        ),
      ),
    );
  }
}

class _GeneratedStartingPoints extends StatelessWidget {
  final List<Map<String, dynamic>> results;

  const _GeneratedStartingPoints({required this.results});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text(
                'Choose a starting point',
                style: AppTypography.editorialMedium,
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                itemCount: results.length,
                itemBuilder: (context, index) {
                  final result = results[index];
                  final items = (result['items'] as List).cast<ClothingItem>();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: PaperCard(
                      child: InkWell(
                        onTap: () => Navigator.pop(context, result),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                height: 120,
                                child: Row(
                                  children: items
                                      .take(4)
                                      .map(
                                        (item) => Expanded(
                                          child: Image.file(
                                            File(item.imagePath),
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(Icons.checkroom),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                result['name']?.toString() ?? 'Starting look',
                                style: AppTypography.titleMedium,
                              ),
                              if ((result['reasoning']?.toString() ?? '')
                                  .isNotEmpty)
                                Text(
                                  result['reasoning'].toString(),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.bodySmall.copyWith(
                                    color: context.colors.textSecondary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntentRow extends StatelessWidget {
  final StudioState state;
  final VoidCallback onOccasion;
  final VoidCallback onTime;
  const _IntentRow({
    required this.state,
    required this.onOccasion,
    required this.onTime,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        children: [
          IntentPill(
            label: state.occasion.label,
            icon: Icons.event_outlined,
            onTap: onOccasion,
          ),
          const SizedBox(width: 8),
          IntentPill(
            label: state.timeOfDay.label,
            icon: Icons.schedule,
            onTap: onTime,
          ),
          if (state.anchorItemId != null) ...[
            const SizedBox(width: 8),
            const IntentPill(
              label: 'Anchor pinned',
              icon: Icons.push_pin,
              selected: true,
            ),
          ],
        ],
      ),
    );
  }
}

class _StudioCanvas extends StatelessWidget {
  final StudioState state;
  final ValueChanged<StudioSlot> onEmptySlot;
  final ValueChanged<StudioSlot> onItem;

  const _StudioCanvas({
    required this.state,
    required this.onEmptySlot,
    required this.onItem,
  });

  @override
  Widget build(BuildContext context) {
    return PaperCard(
      color: context.colors.surface,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final positions = _positions(constraints.biggest);
          final emptyPositions = state.items.isEmpty
              ? _initialEmptyPositions(constraints.biggest)
              : positions;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _PaperGrainPainter(context.colors.surfaceBorder),
                ),
              ),
              if (state.items.isEmpty)
                Positioned.fill(
                  child: Align(
                    alignment: const Alignment(0, -0.04),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Your canvas is open.',
                            style: AppTypography.editorialMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Choose a piece below and follow your instinct.',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyMedium.copyWith(
                              color: context.colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              for (final entry in positions.entries)
                if (state.visibleItems[entry.key] != null)
                  Positioned.fromRect(
                    rect: entry.value,
                    child: _CanvasGarment(
                      key: ValueKey(
                        '${entry.key.name}-${state.visibleItems[entry.key]}',
                      ),
                      itemId: state.visibleItems[entry.key]!,
                      pinned: state.pinnedSlots.contains(entry.key),
                      preview: state.previewChanges.containsKey(entry.key),
                      onTap: () => onItem(entry.key),
                    ),
                  ),
              for (final slot in _relevantEmptySlots(state))
                Positioned.fromRect(
                  rect: emptyPositions[slot]!,
                  child: _EmptySlot(slot: slot, onTap: () => onEmptySlot(slot)),
                ),
            ],
          );
        },
      ),
    );
  }

  Map<StudioSlot, Rect> _positions(Size size) {
    final w = size.width;
    final h = size.height;
    return {
      StudioSlot.outerwear: Rect.fromLTWH(w * .06, h * .07, w * .38, h * .42),
      StudioSlot.upperBody: Rect.fromLTWH(w * .28, h * .05, w * .43, h * .40),
      StudioSlot.onePiece: Rect.fromLTWH(w * .27, h * .05, w * .46, h * .70),
      StudioSlot.lowerBody: Rect.fromLTWH(w * .30, h * .42, w * .40, h * .40),
      StudioSlot.footwear: Rect.fromLTWH(w * .28, h * .78, w * .44, h * .18),
      StudioSlot.accessory: Rect.fromLTWH(w * .70, h * .25, w * .25, h * .28),
    };
  }

  Map<StudioSlot, Rect> _initialEmptyPositions(Size size) {
    const targetSize = 64.0;
    final introHeight = (size.height * .22).clamp(78.0, 104.0);
    final introCenter = size.height * .48;
    final introTop = introCenter - introHeight / 2;
    final introBottom = introTop + introHeight;
    final topCenter = (size.height * .16)
        .clamp(targetSize / 2, introTop - targetSize / 2 - 24)
        .toDouble();
    final bottomCenter = (size.height * .72)
        .clamp(introBottom + targetSize / 2 + 24, size.height - targetSize / 2)
        .toDouble();
    final left = (size.width - targetSize) / 2;
    return {
      StudioSlot.upperBody: Rect.fromLTWH(
        left,
        topCenter - targetSize / 2,
        targetSize,
        targetSize,
      ),
      StudioSlot.lowerBody: Rect.fromLTWH(
        left,
        bottomCenter - targetSize / 2,
        targetSize,
        targetSize,
      ),
    };
  }

  Set<StudioSlot> _relevantEmptySlots(StudioState state) {
    final slots = <StudioSlot>{};
    if (state.items.containsKey(StudioSlot.onePiece)) {
      slots.addAll({
        StudioSlot.outerwear,
        StudioSlot.footwear,
        StudioSlot.accessory,
      });
    } else {
      slots.addAll({StudioSlot.upperBody, StudioSlot.lowerBody});
      if (state.items.isNotEmpty) {
        slots.addAll({
          StudioSlot.outerwear,
          StudioSlot.footwear,
          StudioSlot.accessory,
        });
      }
    }
    return slots.where((slot) => !state.items.containsKey(slot)).toSet();
  }
}

class _CanvasGarment extends StatelessWidget {
  final String itemId;
  final bool pinned;
  final bool preview;
  final VoidCallback onTap;
  const _CanvasGarment({
    super.key,
    required this.itemId,
    required this.pinned,
    this.preview = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final item = DatabaseService.getClothingItem(itemId);
    if (item == null) return const SizedBox.shrink();
    return Semantics(
      button: true,
      label: '${item.category.label}${pinned ? ', pinned' : ''}',
      child: GestureDetector(
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: .88, end: 1),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 230),
          curve: Curves.easeOutBack,
          builder: (_, value, child) =>
              Transform.scale(scale: value, child: child),
          child: Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.none,
            children: [
              Image.file(
                File(item.imagePath),
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) =>
                    const Icon(Icons.checkroom, size: 44),
              ),
              if (pinned)
                const Positioned(
                  right: 0,
                  top: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.coral,
                      shape: BoxShape.circle,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(6),
                      child: Icon(
                        Icons.push_pin,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              if (preview)
                const Positioned(
                  left: 0,
                  top: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.butter,
                      borderRadius: BorderRadius.all(Radius.circular(99)),
                    ),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Text('Preview'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptySlot extends StatefulWidget {
  final StudioSlot slot;
  final VoidCallback onTap;
  const _EmptySlot({required this.slot, required this.onTap});

  @override
  State<_EmptySlot> createState() => _EmptySlotState();
}

class _EmptySlotState extends State<_EmptySlot> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      key: ValueKey('studio-empty-${widget.slot.name}'),
      button: true,
      label: 'Add ${widget.slot.label}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapCancel: () => setState(() => _pressed = false),
        onTapUp: (_) => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: _pressed ? .94 : 1,
          duration: const Duration(milliseconds: 140),
          child: AnimatedOpacity(
            opacity: _pressed ? .62 : 1,
            duration: const Duration(milliseconds: 140),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.add, size: 20),
                const SizedBox(height: 3),
                Text(widget.slot.label, style: AppTypography.labelMedium),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AssistantBar extends StatelessWidget {
  final StudioState state;
  final VoidCallback onSuggest;
  final VoidCallback onComplete;
  final VoidCallback onExplain;
  const _AssistantBar({
    required this.state,
    required this.onSuggest,
    required this.onComplete,
    required this.onExplain,
  });

  @override
  Widget build(BuildContext context) {
    if (state.items.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 54,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
        children: [
          if (state.isAiBusy) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: SizedBox.square(
                dimension: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            const SizedBox(width: 8),
          ],
          IntentPill(
            label: 'Suggest next',
            icon: Icons.lightbulb_outline,
            onTap: state.isAiBusy ? null : onSuggest,
          ),
          const SizedBox(width: 8),
          IntentPill(
            label: 'Complete',
            icon: Icons.auto_fix_high,
            onTap: state.isAiBusy ? null : onComplete,
          ),
          const SizedBox(width: 8),
          IntentPill(
            label: 'Why it works',
            icon: Icons.chat_bubble_outline,
            onTap: state.isAiBusy ? null : onExplain,
          ),
        ],
      ),
    );
  }
}

class _BottomActions extends StatelessWidget {
  final bool canSave;
  final VoidCallback onAdd;
  final VoidCallback onSave;
  const _BottomActions({
    required this.canSave,
    required this.onAdd,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 350;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              SizedBox(
                width: compact ? 96 : 142,
                child: OutlinedButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add),
                  label: Text(compact ? 'Add' : 'Add piece'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: compact
                    ? ElevatedButton(
                        onPressed: canSave ? onSave : null,
                        child: Text(canSave ? 'Save look' : 'Add base'),
                      )
                    : ElevatedButton.icon(
                        onPressed: canSave ? onSave : null,
                        icon: const Icon(Icons.bookmark_outline),
                        label: Text(
                          canSave ? 'Save look' : 'Add the base pieces',
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GarmentTray extends StatefulWidget {
  final StudioSlot slot;
  final List<ClothingItem> items;
  const _GarmentTray({required this.slot, required this.items});

  @override
  State<_GarmentTray> createState() => _GarmentTrayState();
}

class _GarmentTrayState extends State<_GarmentTray> {
  String query = '';
  bool favoritesOnly = false;
  StyleType? style;

  @override
  Widget build(BuildContext context) {
    final items = widget.items.where((item) {
      if (favoritesOnly && !item.isFavorite) return false;
      if (style != null && item.style != style) return false;
      final searchable =
          '${item.category.label} ${item.brand ?? ''} ${item.notes ?? ''}'
              .toLowerCase();
      return searchable.contains(query.toLowerCase());
    }).toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .76,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Text(
                'Choose ${widget.slot.label.toLowerCase()}',
                style: AppTypography.editorialMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                onChanged: (value) => setState(() => query = value),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search this section',
                ),
              ),
            ),
            SizedBox(
              height: 56,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 8,
                ),
                children: [
                  FilterChip(
                    label: const Text('Favourites'),
                    selected: favoritesOnly,
                    onSelected: (value) =>
                        setState(() => favoritesOnly = value),
                  ),
                  const SizedBox(width: 8),
                  ...StyleType.values
                      .take(6)
                      .map(
                        (value) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(value.label),
                            selected: style == value,
                            onSelected: (selected) =>
                                setState(() => style = selected ? value : null),
                          ),
                        ),
                      ),
                ],
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: Text(
                        'Nothing here yet.',
                        style: AppTypography.titleMedium,
                      ),
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            childAspectRatio: .68,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                          ),
                      itemCount: items.length,
                      itemBuilder: (_, index) => _TrayItem(
                        item: items[index],
                        onTap: () => Navigator.pop(context, items[index]),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrayItem extends StatelessWidget {
  final ClothingItem item;
  final VoidCallback onTap;
  const _TrayItem({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: context.colors.surfaceBorder),
        ),
        child: Column(
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(7),
                    child: Image.file(
                      File(item.imagePath),
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => const Icon(Icons.checkroom),
                    ),
                  ),
                  if (item.isFavorite)
                    const Positioned(
                      right: 7,
                      top: 7,
                      child: Icon(
                        Icons.favorite,
                        size: 16,
                        color: AppColors.coral,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                item.category.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.labelMedium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnumPicker<T> extends StatelessWidget {
  final String title;
  final List<T> values;
  final String Function(T) label;
  const _EnumPicker({
    required this.title,
    required this.values,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: AppTypography.editorialMedium),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: values
                  .map(
                    (value) => ActionChip(
                      label: Text(label(value)),
                      onPressed: () => Navigator.pop(context, value),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaperGrainPainter extends CustomPainter {
  final Color color;
  const _PaperGrainPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: .18);
    for (var y = 18.0; y < size.height; y += 28) {
      canvas.drawLine(Offset(14, y), Offset(size.width - 14, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _PaperGrainPainter oldDelegate) =>
      oldDelegate.color != color;
}
