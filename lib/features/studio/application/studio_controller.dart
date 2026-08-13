import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/clothing_item.dart';
import '../../../models/outfit.dart';
import '../../../models/outfit_draft.dart';
import '../../../services/database_service.dart';
import '../../../services/style_preference_service.dart';
import '../domain/studio_slot.dart';

final studioControllerProvider =
    StateNotifierProvider.autoDispose<StudioController, StudioState>((ref) {
      return StudioController();
    });

class StudioSnapshot {
  final Map<StudioSlot, String> items;
  final Set<StudioSlot> pinnedSlots;

  const StudioSnapshot(this.items, this.pinnedSlots);
}

class StudioState {
  final String draftId;
  final Map<StudioSlot, String> items;
  final Set<StudioSlot> pinnedSlots;
  final String? anchorItemId;
  final OccasionType occasion;
  final TimeOfDayType timeOfDay;
  final String instruction;
  final DateTime createdAt;
  final bool initialized;
  final bool isAiBusy;
  final int aiInteractionCount;
  final int acceptedSuggestionCount;
  final String creationMode;
  final Map<StudioSlot, String> previewChanges;
  final List<StudioSnapshot> undoStack;
  final List<StudioSnapshot> redoStack;

  StudioState({
    required this.draftId,
    this.items = const {},
    this.pinnedSlots = const {},
    this.anchorItemId,
    this.occasion = OccasionType.casual,
    this.timeOfDay = TimeOfDayType.morning,
    this.instruction = '',
    DateTime? createdAt,
    this.initialized = false,
    this.isAiBusy = false,
    this.aiInteractionCount = 0,
    this.acceptedSuggestionCount = 0,
    this.creationMode = 'manual',
    this.previewChanges = const {},
    this.undoStack = const [],
    this.redoStack = const [],
  }) : createdAt = createdAt ?? DateTime.now();

  bool get canSave => isCompleteStudioLook(items);
  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;
  bool get isPreviewing => previewChanges.isNotEmpty;
  Map<StudioSlot, String> get visibleItems => {...items, ...previewChanges};

  StudioState copyWith({
    String? draftId,
    Map<StudioSlot, String>? items,
    Set<StudioSlot>? pinnedSlots,
    String? anchorItemId,
    bool clearAnchor = false,
    OccasionType? occasion,
    TimeOfDayType? timeOfDay,
    String? instruction,
    DateTime? createdAt,
    bool? initialized,
    bool? isAiBusy,
    int? aiInteractionCount,
    int? acceptedSuggestionCount,
    String? creationMode,
    Map<StudioSlot, String>? previewChanges,
    List<StudioSnapshot>? undoStack,
    List<StudioSnapshot>? redoStack,
  }) {
    return StudioState(
      draftId: draftId ?? this.draftId,
      items: items ?? this.items,
      pinnedSlots: pinnedSlots ?? this.pinnedSlots,
      anchorItemId: clearAnchor ? null : anchorItemId ?? this.anchorItemId,
      occasion: occasion ?? this.occasion,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      instruction: instruction ?? this.instruction,
      createdAt: createdAt ?? this.createdAt,
      initialized: initialized ?? this.initialized,
      isAiBusy: isAiBusy ?? this.isAiBusy,
      aiInteractionCount: aiInteractionCount ?? this.aiInteractionCount,
      acceptedSuggestionCount:
          acceptedSuggestionCount ?? this.acceptedSuggestionCount,
      creationMode: creationMode ?? this.creationMode,
      previewChanges: previewChanges ?? this.previewChanges,
      undoStack: undoStack ?? this.undoStack,
      redoStack: redoStack ?? this.redoStack,
    );
  }
}

class StudioController extends StateNotifier<StudioState> {
  StudioController()
    : super(
        StudioState(draftId: DateTime.now().microsecondsSinceEpoch.toString()),
      );

  Timer? _saveTimer;

  Future<void> restoreDraft() async {
    final draft = DatabaseService.getActiveOutfitDraft();
    if (draft == null) {
      state = state.copyWith(initialized: true);
      return;
    }

    final available = {
      for (final item in DatabaseService.getAvailableItems()) item.id: item,
    };
    final items = <StudioSlot, String>{};
    for (final entry in draft.itemIdsBySlot.entries) {
      final slot = StudioSlot.values
          .where((s) => s.name == entry.key)
          .firstOrNull;
      final item = available[entry.value];
      if (slot != null && item != null && slot.accepts(item.category)) {
        items[slot] = entry.value;
      }
    }
    final pinned = draft.pinnedSlots
        .map(
          (name) => StudioSlot.values.where((s) => s.name == name).firstOrNull,
        )
        .whereType<StudioSlot>()
        .where(items.containsKey)
        .toSet();

    state = StudioState(
      draftId: draft.id,
      items: items,
      pinnedSlots: pinned,
      anchorItemId: available.containsKey(draft.anchorItemId)
          ? draft.anchorItemId
          : null,
      occasion:
          OccasionType.values.elementAtOrNull(draft.occasionIndex) ??
          OccasionType.casual,
      timeOfDay:
          TimeOfDayType.values.elementAtOrNull(draft.timeOfDayIndex) ??
          TimeOfDayType.morning,
      instruction: draft.lastInstruction ?? '',
      createdAt: draft.createdAt,
      creationMode: draft.creationMode,
      aiInteractionCount: draft.aiInteractionCount,
      acceptedSuggestionCount: draft.acceptedSuggestionCount,
      initialized: true,
    );
    _scheduleSave();
  }

  Future<void> startFresh({ClothingItem? anchor}) async {
    _saveTimer?.cancel();
    final items = <StudioSlot, String>{};
    final pinned = <StudioSlot>{};
    if (anchor != null && anchor.isAvailable) {
      final slot = StudioSlot.forCategory(anchor.category);
      if (slot != null) {
        items[slot] = anchor.id;
        pinned.add(slot);
      }
    }
    state = StudioState(
      draftId: DateTime.now().microsecondsSinceEpoch.toString(),
      items: items,
      pinnedSlots: pinned,
      anchorItemId: anchor?.id,
      timeOfDay: _currentTimeOfDay(),
      initialized: true,
    );
    await _persistNow();
  }

  Future<void> loadOutfit(Outfit outfit) async {
    final items = <StudioSlot, String>{};
    for (final id in outfit.itemIds) {
      final item = DatabaseService.getClothingItem(id);
      if (item == null || !item.isAvailable) continue;
      final slot = StudioSlot.forCategory(item.category);
      if (slot != null && !items.containsKey(slot)) items[slot] = id;
    }
    state = StudioState(
      draftId: DateTime.now().microsecondsSinceEpoch.toString(),
      items: items,
      anchorItemId: outfit.anchorItemId,
      occasion: outfit.occasion,
      timeOfDay: outfit.timeOfDay,
      creationMode:
          outfit.creationMode ??
          (outfit.aiGenerated == true ? 'generated' : 'manual'),
      initialized: true,
    );
    await _persistNow();
  }

  Future<void> loadGeneratedItems(List<ClothingItem> generatedItems) async {
    final items = <StudioSlot, String>{};
    for (final item in generatedItems) {
      if (!item.isAvailable) continue;
      final slot = StudioSlot.forCategory(item.category);
      if (slot != null && !items.containsKey(slot)) items[slot] = item.id;
    }
    if (items.containsKey(StudioSlot.onePiece)) {
      items.remove(StudioSlot.upperBody);
      items.remove(StudioSlot.lowerBody);
    }
    state = StudioState(
      draftId: DateTime.now().microsecondsSinceEpoch.toString(),
      items: items,
      occasion: state.occasion,
      timeOfDay: state.timeOfDay,
      instruction: state.instruction,
      creationMode: 'generated',
      aiInteractionCount: state.aiInteractionCount + 1,
      initialized: true,
    );
    await _persistNow();
  }

  Set<StudioSlot> occupiedConflicts(StudioSlot slot) =>
      conflictsFor(slot).where(state.items.containsKey).toSet();

  Set<StudioSlot> pinnedConflicts(StudioSlot slot) =>
      occupiedConflicts(slot).intersection(state.pinnedSlots);

  bool placeItem(ClothingItem item, {bool replaceConflicts = false}) {
    if (!item.isAvailable) return false;
    final slot = StudioSlot.forCategory(item.category);
    if (slot == null) return false;
    final pinnedConflictsForItem = pinnedConflicts(slot);
    if (pinnedConflictsForItem.isNotEmpty) return false;
    final occupied = occupiedConflicts(slot);
    if (occupied.isNotEmpty && !replaceConflicts) return false;

    _pushUndo();
    final nextItems = Map<StudioSlot, String>.from(state.items);
    final nextPinned = Set<StudioSlot>.from(state.pinnedSlots);
    for (final conflict in occupied) {
      nextItems.remove(conflict);
      nextPinned.remove(conflict);
    }
    nextItems[slot] = item.id;
    state = state.copyWith(
      items: nextItems,
      pinnedSlots: nextPinned,
      redoStack: const [],
    );
    _scheduleSave();
    return true;
  }

  void remove(StudioSlot slot) {
    if (!state.items.containsKey(slot)) return;
    _pushUndo();
    final items = Map<StudioSlot, String>.from(state.items)..remove(slot);
    final pins = Set<StudioSlot>.from(state.pinnedSlots)..remove(slot);
    state = state.copyWith(
      items: items,
      pinnedSlots: pins,
      redoStack: const [],
    );
    _scheduleSave();
  }

  void togglePin(StudioSlot slot) {
    if (!state.items.containsKey(slot)) return;
    _pushUndo();
    final pins = Set<StudioSlot>.from(state.pinnedSlots);
    pins.contains(slot) ? pins.remove(slot) : pins.add(slot);
    state = state.copyWith(pinnedSlots: pins, redoStack: const []);
    _scheduleSave();
  }

  void setOccasion(OccasionType occasion) {
    state = state.copyWith(occasion: occasion);
    _scheduleSave();
  }

  void setTimeOfDay(TimeOfDayType timeOfDay) {
    state = state.copyWith(timeOfDay: timeOfDay);
    _scheduleSave();
  }

  void setInstruction(String instruction) {
    state = state.copyWith(instruction: instruction);
    _scheduleSave();
  }

  void undo() {
    if (!state.canUndo) return;
    final undo = [...state.undoStack];
    final snapshot = undo.removeLast();
    final redo = [...state.redoStack, _snapshot()];
    state = state.copyWith(
      items: snapshot.items,
      pinnedSlots: snapshot.pinnedSlots,
      undoStack: undo,
      redoStack: redo.takeLast(20),
    );
    _scheduleSave();
  }

  void redo() {
    if (!state.canRedo) return;
    final redo = [...state.redoStack];
    final snapshot = redo.removeLast();
    final undo = [...state.undoStack, _snapshot()];
    state = state.copyWith(
      items: snapshot.items,
      pinnedSlots: snapshot.pinnedSlots,
      undoStack: undo.takeLast(20),
      redoStack: redo,
    );
    _scheduleSave();
  }

  Future<Outfit?> saveLook({String? name}) async {
    if (!state.canSave) return null;
    final mode = state.creationMode == 'generated'
        ? 'generated'
        : state.acceptedSuggestionCount > 0
        ? 'assisted'
        : 'manual';
    final outfit = Outfit(
      itemIds: state.items.values.toList(),
      occasionIndex: state.occasion.index,
      timeOfDayIndex: state.timeOfDay.index,
      name: name?.trim().isEmpty == true ? null : name?.trim(),
      aiGenerated: mode == 'generated',
      creationMode: mode,
      anchorItemId: state.anchorItemId,
      aiInteractionCount: state.aiInteractionCount,
      acceptedSuggestionCount: state.acceptedSuggestionCount,
    );
    await DatabaseService.saveOutfit(outfit);
    await StylePreferenceService.recordSaved(outfit.itemIds);
    await DatabaseService.clearActiveOutfitDraft();
    return outfit;
  }

  Future<void> discard() async {
    _saveTimer?.cancel();
    await DatabaseService.clearActiveOutfitDraft();
    state = StudioState(
      draftId: DateTime.now().microsecondsSinceEpoch.toString(),
      initialized: true,
      timeOfDay: _currentTimeOfDay(),
    );
  }

  void noteAiRequest() {
    state = state.copyWith(
      isAiBusy: true,
      aiInteractionCount: state.aiInteractionCount + 1,
    );
  }

  void endAiRequest() => state = state.copyWith(isAiBusy: false);

  void previewAiChanges(Map<StudioSlot, String> changes) {
    if (changes.keys.any(state.pinnedSlots.contains)) return;
    state = state.copyWith(previewChanges: Map.from(changes));
  }

  void clearAiPreview() {
    if (!state.isPreviewing) return;
    state = state.copyWith(previewChanges: const {});
  }

  void applyAiChanges(Map<StudioSlot, String> changes) {
    if (changes.keys.any(state.pinnedSlots.contains)) return;
    _pushUndo();
    final items = Map<StudioSlot, String>.from(state.items)..addAll(changes);
    state = state.copyWith(
      items: items,
      creationMode: state.creationMode == 'generated'
          ? 'generated'
          : 'assisted',
      acceptedSuggestionCount: state.acceptedSuggestionCount + 1,
      previewChanges: const {},
      redoStack: const [],
      isAiBusy: false,
    );
    _scheduleSave();
  }

  void _pushUndo() {
    state = state.copyWith(
      undoStack: [...state.undoStack, _snapshot()].takeLast(20),
    );
  }

  StudioSnapshot _snapshot() => StudioSnapshot(
    Map<StudioSlot, String>.from(state.items),
    Set<StudioSlot>.from(state.pinnedSlots),
  );

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 300), _persistNow);
  }

  Future<void> _persistNow() async {
    if (!state.initialized) return;
    await DatabaseService.saveActiveOutfitDraft(
      OutfitDraft(
        id: state.draftId,
        itemIdsBySlot: state.items.map(
          (slot, itemId) => MapEntry(slot.name, itemId),
        ),
        pinnedSlots: state.pinnedSlots.map((slot) => slot.name).toList(),
        anchorItemId: state.anchorItemId,
        occasionIndex: state.occasion.index,
        timeOfDayIndex: state.timeOfDay.index,
        lastInstruction: state.instruction,
        createdAt: state.createdAt,
        updatedAt: DateTime.now(),
        creationMode: state.creationMode,
        aiInteractionCount: state.aiInteractionCount,
        acceptedSuggestionCount: state.acceptedSuggestionCount,
      ),
    );
  }

  static TimeOfDayType _currentTimeOfDay() {
    final hour = DateTime.now().hour;
    if (hour < 11) return TimeOfDayType.morning;
    if (hour < 16) return TimeOfDayType.noon;
    if (hour < 20) return TimeOfDayType.evening;
    return TimeOfDayType.night;
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    super.dispose();
  }
}

extension _IterableTail<T> on Iterable<T> {
  List<T> takeLast(int count) {
    final list = toList();
    return list.length <= count ? list : list.sublist(list.length - count);
  }
}
