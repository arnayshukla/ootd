import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/clothing_item.dart';
import '../../../models/wardrobe_import_draft.dart';
import '../../../services/analytics_service.dart';
import '../../../services/color_service.dart';
import '../../../services/database_service.dart';
import '../../../services/ml_service.dart';

typedef WardrobeImportArgs = ({String entryPoint, bool firstRun});

final wardrobeImportControllerProvider = StateNotifierProvider.autoDispose
    .family<WardrobeImportController, WardrobeImportState, WardrobeImportArgs>(
      (ref, args) => WardrobeImportController(
        entryPoint: args.entryPoint,
        firstRun: args.firstRun,
      ),
    );

class WardrobeImportState {
  final WardrobeImportDraft? draft;
  final bool initialized;
  final bool isProcessing;
  final bool isCommitting;
  final String? message;

  const WardrobeImportState({
    this.draft,
    this.initialized = false,
    this.isProcessing = false,
    this.isCommitting = false,
    this.message,
  });

  List<WardrobeImportItemDraft> get items => draft?.items ?? const [];
  int get selectedReadyCount => items.where((item) => item.canSave).length;
  int get unresolvedCount => items
      .where((item) => item.status == WardrobeImportStatus.needsCategory)
      .length;
  bool get allReadySelected {
    final ready = items.where(_isReadyToSelect).toList();
    return ready.isNotEmpty && ready.every((item) => item.selected);
  }
  bool get hasPendingItems =>
      items.any((item) => item.status != WardrobeImportStatus.saved);

  WardrobeImportState copyWith({
    WardrobeImportDraft? draft,
    bool? initialized,
    bool? isProcessing,
    bool? isCommitting,
    String? message,
    bool clearMessage = false,
  }) {
    return WardrobeImportState(
      draft: draft ?? this.draft,
      initialized: initialized ?? this.initialized,
      isProcessing: isProcessing ?? this.isProcessing,
      isCommitting: isCommitting ?? this.isCommitting,
      message: clearMessage ? null : message ?? this.message,
    );
  }
}

class WardrobeImportController extends StateNotifier<WardrobeImportState> {
  final String entryPoint;
  final bool firstRun;
  bool _processingQueue = false;

  WardrobeImportController({required this.entryPoint, required this.firstRun})
    : super(const WardrobeImportState());

  Future<void> initialize() async {
    final existing = DatabaseService.getActiveWardrobeImportDraft();
    if (existing == null || !_isValidSessionId(existing.id)) {
      if (existing != null) {
        await DatabaseService.clearActiveWardrobeImportDraft();
      }
      state = WardrobeImportState(
        draft: WardrobeImportDraft(entryPoint: entryPoint, firstRun: firstRun),
        initialized: true,
      );
      await AnalyticsService.trackWardrobeImportOpened(
        entryPoint: entryPoint,
        resumed: false,
      );
      return;
    }

    final validItems = <WardrobeImportItemDraft>[];
    for (final item in existing.items) {
      if (!await File(item.imagePath).exists()) continue;
      validItems.add(
        item.status == WardrobeImportStatus.analyzing
            ? item.copyWith(statusIndex: WardrobeImportStatus.queued.index)
            : item,
      );
    }
    final restored = existing.copyWith(items: validItems);
    state = WardrobeImportState(draft: restored, initialized: true);
    await DatabaseService.saveActiveWardrobeImportDraft(restored);
    await AnalyticsService.trackWardrobeImportOpened(
      entryPoint: entryPoint,
      resumed: true,
    );
    await AnalyticsService.trackWardrobeImportResumed(validItems.length);
    unawaited(processQueue());
  }

  Future<int> addFiles(List<XFile> files, {required String source}) async {
    if (files.isEmpty) return 0;
    final draft =
        state.draft ??
        WardrobeImportDraft(entryPoint: entryPoint, firstRun: firstRun);
    final remaining = 15 - draft.items.length;
    if (remaining <= 0) {
      state = state.copyWith(
        message: 'You can review up to 15 pieces at once.',
      );
      return 0;
    }
    final accepted = files.take(remaining).toList(growable: false);
    final directory = await _sessionDirectory(draft.id);
    final added = <WardrobeImportItemDraft>[];
    for (var index = 0; index < accepted.length; index++) {
      final file = accepted[index];
      final extension = _safeExtension(file.path);
      final target = File(
        '${directory.path}/${DateTime.now().microsecondsSinceEpoch}_$index$extension',
      );
      await File(file.path).copy(target.path);
      added.add(WardrobeImportItemDraft(sourcePath: target.path));
    }
    final updated = draft.copyWith(
      source: source,
      items: [...draft.items, ...added],
    );
    state = state.copyWith(draft: updated, clearMessage: true);
    await DatabaseService.saveActiveWardrobeImportDraft(updated);
    await AnalyticsService.trackWardrobeImportSourceSelected(source);
    await AnalyticsService.trackWardrobePhotosSelected(
      source: source,
      count: added.length,
    );
    unawaited(processQueue());
    return added.length;
  }

  Future<void> processQueue() async {
    if (_processingQueue) return;
    _processingQueue = true;
    state = state.copyWith(isProcessing: true);
    try {
      while (true) {
        final queued = state.items
            .where((item) => item.status == WardrobeImportStatus.queued)
            .firstOrNull;
        if (queued == null) break;
        await _analyze(queued);
      }
    } finally {
      _processingQueue = false;
      state = state.copyWith(isProcessing: false);
    }
  }

  Future<void> _analyze(WardrobeImportItemDraft item) async {
    await _replaceItem(
      item.copyWith(
        statusIndex: WardrobeImportStatus.analyzing.index,
        clearError: true,
      ),
    );
    final stopwatch = Stopwatch()..start();
    try {
      final results = await Future.wait([
        MlService.classifyClothingItemDetailed(item.imagePath),
        ColorService.extractColors(item.imagePath),
      ]);
      final classification = results[0] as FashionClassificationResult?;
      final colors = results[1] as List<String>;
      final category = classification?.category.toAppCategory();
      final analyzed = item.copyWith(
        statusIndex: category == null
            ? WardrobeImportStatus.needsCategory.index
            : WardrobeImportStatus.ready.index,
        suggestedCategoryIndex: category?.index,
        confidence: classification?.confidence,
        dominantColor: colors.firstOrNull,
        colors: colors,
        clearError: true,
      );
      await _replaceItem(analyzed);
      await AnalyticsService.trackWardrobeItemAnalysisCompleted(
        hasSuggestion: category != null,
        durationMs: stopwatch.elapsedMilliseconds,
      );
    } catch (_) {
      await _replaceItem(
        item.copyWith(
          statusIndex: WardrobeImportStatus.failed.index,
          errorCode: 'analysis_failed',
        ),
      );
      await AnalyticsService.trackWardrobeItemAnalysisFailed('analysis_failed');
    }
  }

  Future<void> chooseCategory(String id, ClothingCategory category) async {
    final item = _find(id);
    if (item == null) return;
    final corrected =
        item.suggestedCategoryIndex != null &&
        item.suggestedCategoryIndex != category.index;
    await _replaceItem(
      item.copyWith(
        chosenCategoryIndex: category.index,
        statusIndex: WardrobeImportStatus.ready.index,
        clearError: true,
      ),
    );
    if (corrected) await AnalyticsService.trackWardrobeCategoryCorrected();
  }

  Future<void> updateDetails({
    required String id,
    required String imagePath,
    required ClothingCategory category,
    String? dominantColor,
    List<String>? colors,
    ClothingMaterial? material,
    FitType? fit,
    StyleType? style,
    Pattern? pattern,
    List<Season>? seasons,
    String? brand,
    String? notes,
  }) async {
    final item = _find(id);
    final draft = state.draft;
    if (item == null || draft == null) return;
    var durableEditedPath = imagePath;
    final session = await _sessionDirectory(draft.id);
    if (!imagePath.startsWith('${session.path}/')) {
      final target = File(
        '${session.path}/${DateTime.now().microsecondsSinceEpoch}_edited${_safeExtension(imagePath)}',
      );
      await File(imagePath).copy(target.path);
      durableEditedPath = target.path;
    }
    await _replaceItem(
      item.copyWith(
        editedPath: durableEditedPath,
        chosenCategoryIndex: category.index,
        statusIndex: WardrobeImportStatus.ready.index,
        dominantColor: dominantColor,
        colors: colors,
        materialIndex: material?.index,
        fitIndex: fit?.index,
        styleIndex: style?.index,
        patternIndex: pattern?.index,
        seasonIndices: seasons?.map((season) => season.index).toList(),
        brand: brand,
        notes: notes,
        clearError: true,
      ),
    );
  }

  Future<void> toggleSelected(String id) async {
    final item = _find(id);
    if (item == null || item.status == WardrobeImportStatus.saved) return;
    await _replaceItem(item.copyWith(selected: !item.selected));
  }

  Future<void> setAllReadySelected(bool selected) async {
    final draft = state.draft;
    if (draft == null) return;
    final updated = draft.copyWith(
      items: draft.items
          .map(
            (item) => _isReadyToSelect(item)
                ? item.copyWith(selected: selected)
                : item,
          )
          .toList(),
    );
    state = state.copyWith(draft: updated);
    await DatabaseService.saveActiveWardrobeImportDraft(updated);
  }

  Future<void> retry(String id) async {
    final item = _find(id);
    if (item == null) return;
    await _replaceItem(
      item.copyWith(
        statusIndex: WardrobeImportStatus.queued.index,
        clearError: true,
      ),
    );
    unawaited(processQueue());
  }

  Future<void> remove(String id) async {
    final draft = state.draft;
    final item = _find(id);
    if (draft == null || item == null) return;
    final updated = draft.copyWith(
      items: draft.items.where((candidate) => candidate.id != id).toList(),
    );
    state = state.copyWith(draft: updated);
    await DatabaseService.saveActiveWardrobeImportDraft(updated);
    await _deleteImportFile(item.sourcePath, draft.id);
    if (item.editedPath != null && item.editedPath != item.sourcePath) {
      await _deleteImportFile(item.editedPath!, draft.id);
    }
  }

  Future<List<ClothingItem>> commitSelected() async {
    final draft = state.draft;
    if (draft == null || state.selectedReadyCount == 0) return const [];
    state = state.copyWith(isCommitting: true, clearMessage: true);
    final stopwatch = Stopwatch()..start();
    final saved = <ClothingItem>[];
    final failedIds = <String>{};
    final clothingDirectory = await _clothingDirectory();
    for (final item in draft.items.where((candidate) => candidate.canSave)) {
      try {
        final target = File(
          '${clothingDirectory.path}/${DateTime.now().microsecondsSinceEpoch}_${item.id}.jpg',
        );
        await File(item.imagePath).copy(target.path);
        final clothingItem = ClothingItem(
          imagePath: target.path,
          categoryIndex: item.categoryIndex!,
          dominantColor: item.dominantColor,
          colors: item.colors,
          materialIndex: item.materialIndex,
          fitIndex: item.fitIndex,
          styleIndex: item.styleIndex,
          patternIndex: item.patternIndex,
          seasonIndices: item.seasonIndices,
          brand: item.brand,
          notes: item.notes,
        );
        await DatabaseService.saveClothingItem(clothingItem);
        saved.add(clothingItem);
      } catch (_) {
        failedIds.add(item.id);
      }
    }
    final savedIds = draft.items
        .where((item) => item.canSave && !failedIds.contains(item.id))
        .map((item) => item.id)
        .toSet();
    final remaining = draft.items
        .where((item) => !savedIds.contains(item.id))
        .toList();
    if (remaining.isEmpty) {
      await DatabaseService.clearActiveWardrobeImportDraft();
      await _deleteSessionDirectory(draft.id);
      state = const WardrobeImportState(initialized: true);
    } else {
      final updated = draft.copyWith(items: remaining);
      state = state.copyWith(
        draft: updated,
        isCommitting: false,
        message: failedIds.isEmpty ? null : 'Some pieces could not be saved.',
      );
      await DatabaseService.saveActiveWardrobeImportDraft(updated);
    }
    await AnalyticsService.trackWardrobeItemsCommitted(
      source: draft.source,
      count: saved.length,
      durationMs: stopwatch.elapsedMilliseconds,
    );
    return saved;
  }

  Future<void> discard() async {
    final draft = state.draft;
    if (draft == null) return;
    await AnalyticsService.trackWardrobeImportDiscarded(draft.items.length);
    await DatabaseService.clearActiveWardrobeImportDraft();
    await _deleteSessionDirectory(draft.id);
    state = WardrobeImportState(
      draft: WardrobeImportDraft(entryPoint: entryPoint, firstRun: firstRun),
      initialized: true,
    );
  }

  WardrobeImportItemDraft? _find(String id) =>
      state.items.where((item) => item.id == id).firstOrNull;

  Future<void> _replaceItem(WardrobeImportItemDraft replacement) async {
    final draft = state.draft;
    if (draft == null) return;
    final updated = draft.copyWith(
      items: draft.items
          .map((item) => item.id == replacement.id ? replacement : item)
          .toList(),
    );
    state = state.copyWith(draft: updated);
    await DatabaseService.saveActiveWardrobeImportDraft(updated);
  }

  Future<Directory> _sessionDirectory(String draftId) async {
    if (!_isValidSessionId(draftId)) {
      throw ArgumentError.value(draftId, 'draftId', 'Invalid import session');
    }
    final support = await getApplicationSupportDirectory();
    final directory = Directory('${support.path}/wardrobe_import/$draftId');
    await directory.create(recursive: true);
    return directory;
  }

  Future<Directory> _clothingDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/clothing');
    await directory.create(recursive: true);
    return directory;
  }

  String _safeExtension(String path) {
    final dot = path.lastIndexOf('.');
    if (dot == -1 || path.length - dot > 6) return '.jpg';
    final extension = path.substring(dot).toLowerCase();
    return RegExp(r'^\.[a-z0-9]{2,5}$').hasMatch(extension)
        ? extension
        : '.jpg';
  }

  Future<void> _deleteImportFile(String path, String draftId) async {
    final directory = await _sessionDirectory(draftId);
    final file = File(path);
    if (file.parent.path != directory.path) return;
    final type = await FileSystemEntity.type(file.path, followLinks: false);
    if (type == FileSystemEntityType.file) await file.delete();
  }

  Future<void> _deleteSessionDirectory(String draftId) async {
    if (!_isValidSessionId(draftId)) return;
    final support = await getApplicationSupportDirectory();
    final root = Directory('${support.path}/wardrobe_import');
    final directory = Directory('${root.path}/$draftId');
    if (directory.parent.path != root.path) return;
    final type = await FileSystemEntity.type(
      directory.path,
      followLinks: false,
    );
    if (type == FileSystemEntityType.directory) {
      await directory.delete(recursive: true);
    }
  }
}

bool _isReadyToSelect(WardrobeImportItemDraft item) =>
    item.categoryIndex != null &&
    item.status != WardrobeImportStatus.failed &&
    item.status != WardrobeImportStatus.analyzing &&
    item.status != WardrobeImportStatus.queued &&
    item.status != WardrobeImportStatus.saved;

bool _isValidSessionId(String id) => RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
).hasMatch(id);
