import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// A collapsible section that displays chip options for form fields.
///
/// Supports both single-select and multi-select modes.
/// When collapsed, shows the selected value(s) as a summary.
/// When expanded, shows all options as selectable chips.
class ExpandableChipSection<T> extends StatefulWidget {
  /// Section title displayed in the header
  final String title;

  /// List of available options
  final List<T> options;

  /// Currently selected value (for single-select mode)
  final T? selectedValue;

  /// Currently selected values (for multi-select mode)
  final List<T>? selectedValues;

  /// Function to convert option to display label
  final String Function(T) labelBuilder;

  /// Callback when selection changes (single-select mode)
  final void Function(T?)? onSelected;

  /// Callback when selection changes (multi-select mode)
  final void Function(List<T>)? onMultiSelected;

  /// Whether the section starts expanded
  final bool initiallyExpanded;

  /// Whether this field is required (shows asterisk)
  final bool isRequired;

  /// Enable multi-select mode (e.g., for seasons)
  final bool allowMultiple;

  /// Optional icon to show next to the title
  final IconData? icon;

  /// Custom "Other" option handling - shows text field when selected
  final T? otherOption;

  /// Current custom value for "Other" option
  final String? customValue;

  /// Callback when custom value changes
  final void Function(String)? onCustomValueChanged;

  const ExpandableChipSection({
    super.key,
    required this.title,
    required this.options,
    required this.labelBuilder,
    this.selectedValue,
    this.selectedValues,
    this.onSelected,
    this.onMultiSelected,
    this.initiallyExpanded = false,
    this.isRequired = false,
    this.allowMultiple = false,
    this.icon,
    this.otherOption,
    this.customValue,
    this.onCustomValueChanged,
  }) : assert(
         (allowMultiple && onMultiSelected != null) ||
             (!allowMultiple && onSelected != null),
         'Provide onMultiSelected for multi-select or onSelected for single-select',
       );

  @override
  State<ExpandableChipSection<T>> createState() =>
      _ExpandableChipSectionState<T>();
}

class _ExpandableChipSectionState<T> extends State<ExpandableChipSection<T>>
    with SingleTickerProviderStateMixin {
  late bool _isExpanded;
  late AnimationController _animationController;
  late Animation<double> _expandAnimation;
  late Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _expandAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );

    _rotationAnimation = Tween<double>(
      begin: 0,
      end: 0.5,
    ).animate(_expandAnimation);

    if (_isExpanded) {
      _animationController.value = 1.0;
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _animationController.forward();
      } else {
        _animationController.reverse();
      }
    });
  }

  String _getSelectionSummary() {
    if (widget.allowMultiple) {
      final selected = widget.selectedValues ?? [];
      if (selected.isEmpty) return 'Not set';
      if (selected.length == 1) return widget.labelBuilder(selected.first);
      return '${selected.length} selected';
    } else {
      if (widget.selectedValue == null) return 'Not set';
      // If "Other" is selected and we have a custom value, show it
      if (widget.otherOption != null &&
          widget.selectedValue == widget.otherOption &&
          widget.customValue != null &&
          widget.customValue!.isNotEmpty) {
        return widget.customValue!;
      }
      return widget.labelBuilder(widget.selectedValue as T);
    }
  }

  bool _isSelected(T option) {
    if (widget.allowMultiple) {
      return widget.selectedValues?.contains(option) ?? false;
    }
    return widget.selectedValue == option;
  }

  void _handleChipTap(T option) {
    if (widget.allowMultiple) {
      final currentSelection = List<T>.from(widget.selectedValues ?? []);
      if (currentSelection.contains(option)) {
        currentSelection.remove(option);
      } else {
        currentSelection.add(option);
      }
      widget.onMultiSelected?.call(currentSelection);
    } else {
      // Toggle selection - tap again to deselect (unless required)
      if (widget.selectedValue == option && !widget.isRequired) {
        widget.onSelected?.call(null);
      } else {
        widget.onSelected?.call(option);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasSelection = widget.allowMultiple
        ? (widget.selectedValues?.isNotEmpty ?? false)
        : widget.selectedValue != null;

    final showOtherTextField =
        widget.otherOption != null &&
        widget.selectedValue == widget.otherOption;

    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasSelection
              ? context.accentColor.withValues(alpha: 0.3)
              : context.colors.surfaceBorder,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header - always visible
          InkWell(
            onTap: _toggleExpanded,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  // Optional icon
                  if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      size: 20,
                      color: hasSelection
                          ? context.accentColor
                          : context.colors.textTertiary,
                    ),
                    const SizedBox(width: 10),
                  ],

                  // Title with optional required indicator
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          widget.title,
                          style: AppTypography.labelLarge.copyWith(
                            color: hasSelection
                                ? context.colors.textPrimary
                                : context.colors.textSecondary,
                          ),
                        ),
                        if (widget.isRequired)
                          Text(
                            ' *',
                            style: AppTypography.labelLarge.copyWith(
                              color: AppColors.error,
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Selection summary chip (when collapsed)
                  if (!_isExpanded) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: hasSelection
                            ? context.accentColor.withValues(alpha: 0.15)
                            : context.colors.surfaceLight,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        _getSelectionSummary(),
                        style: AppTypography.labelMedium.copyWith(
                          color: hasSelection
                              ? context.accentColor
                              : context.colors.textTertiary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],

                  // Expand/collapse indicator
                  RotationTransition(
                    turns: _rotationAnimation,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: context.colors.textTertiary,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Expandable content
          SizeTransition(
            sizeFactor: _expandAnimation,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Divider(height: 1, color: context.colors.surfaceBorder),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.options.map((option) {
                      final isSelected = _isSelected(option);
                      return ChoiceChip(
                        label: Text(widget.labelBuilder(option)),
                        selected: isSelected,
                        onSelected: (_) => _handleChipTap(option),
                        selectedColor: context.accentColor,
                        backgroundColor: context.colors.surfaceLight,
                        labelStyle: AppTypography.labelMedium.copyWith(
                          color: isSelected
                              ? Colors.white
                              : context.colors.textSecondary,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        side: BorderSide(
                          color: isSelected
                              ? context.accentColor
                              : context.colors.surfaceBorder,
                          width: 1,
                        ),
                      );
                    }).toList(),
                  ),
                ),

                // Custom text field for "Other" option
                if (showOtherTextField) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: TextFormField(
                      initialValue: widget.customValue,
                      decoration: InputDecoration(
                        hintText: 'Specify ${widget.title.toLowerCase()}...',
                        hintStyle: AppTypography.bodyMedium.copyWith(
                          color: context.colors.textTertiary,
                        ),
                        filled: true,
                        fillColor: context.colors.surfaceLight,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(
                            color: context.accentColor,
                            width: 1,
                          ),
                        ),
                      ),
                      style: AppTypography.bodyMedium.copyWith(
                        color: context.colors.textPrimary,
                      ),
                      onChanged: widget.onCustomValueChanged,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A simpler expandable section for text inputs like Brand and Notes
class ExpandableTextField extends StatefulWidget {
  final String title;
  final String? value;
  final String hintText;
  final void Function(String) onChanged;
  final bool initiallyExpanded;
  final IconData? icon;
  final int maxLines;

  const ExpandableTextField({
    super.key,
    required this.title,
    required this.onChanged,
    this.value,
    this.hintText = '',
    this.initiallyExpanded = false,
    this.icon,
    this.maxLines = 1,
  });

  @override
  State<ExpandableTextField> createState() => _ExpandableTextFieldState();
}

class _ExpandableTextFieldState extends State<ExpandableTextField>
    with SingleTickerProviderStateMixin {
  late bool _isExpanded;
  late AnimationController _animationController;
  late Animation<double> _expandAnimation;
  late Animation<double> _rotationAnimation;
  late TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;
    _textController = TextEditingController(text: widget.value);

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _expandAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );

    _rotationAnimation = Tween<double>(
      begin: 0,
      end: 0.5,
    ).animate(_expandAnimation);

    if (_isExpanded) {
      _animationController.value = 1.0;
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _animationController.forward();
      } else {
        _animationController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasValue = widget.value != null && widget.value!.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasValue
              ? context.accentColor.withValues(alpha: 0.3)
              : context.colors.surfaceBorder,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          InkWell(
            onTap: _toggleExpanded,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      size: 20,
                      color: hasValue
                          ? context.accentColor
                          : context.colors.textTertiary,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppTypography.labelLarge.copyWith(
                        color: hasValue
                            ? context.colors.textPrimary
                            : context.colors.textSecondary,
                      ),
                    ),
                  ),
                  if (!_isExpanded && hasValue) ...[
                    Container(
                      constraints: const BoxConstraints(maxWidth: 150),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: context.accentColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        widget.value!,
                        style: AppTypography.labelMedium.copyWith(
                          color: context.accentColor,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  RotationTransition(
                    turns: _rotationAnimation,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: context.colors.textTertiary,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Expandable content
          SizeTransition(
            sizeFactor: _expandAnimation,
            child: Column(
              children: [
                Divider(height: 1, color: context.colors.surfaceBorder),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: TextFormField(
                    controller: _textController,
                    decoration: InputDecoration(
                      hintText: widget.hintText,
                      hintStyle: AppTypography.bodyMedium.copyWith(
                        color: context.colors.textTertiary,
                      ),
                      filled: true,
                      fillColor: context.colors.surfaceLight,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                        borderSide: BorderSide(
                          color: context.accentColor,
                          width: 1,
                        ),
                      ),
                    ),
                    style: AppTypography.bodyMedium.copyWith(
                      color: context.colors.textPrimary,
                    ),
                    maxLines: widget.maxLines,
                    onChanged: widget.onChanged,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A group of expandable sections with a shared header
class ExpandableSectionGroup extends StatefulWidget {
  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;
  final IconData? icon;

  const ExpandableSectionGroup({
    super.key,
    required this.title,
    required this.children,
    this.initiallyExpanded = false,
    this.icon,
  });

  @override
  State<ExpandableSectionGroup> createState() => _ExpandableSectionGroupState();
}

class _ExpandableSectionGroupState extends State<ExpandableSectionGroup>
    with SingleTickerProviderStateMixin {
  late bool _isExpanded;
  late AnimationController _animationController;
  late Animation<double> _expandAnimation;
  late Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    _isExpanded = widget.initiallyExpanded;

    _animationController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );

    _expandAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeInOut,
    );

    _rotationAnimation = Tween<double>(
      begin: 0,
      end: 0.5,
    ).animate(_expandAnimation);

    if (_isExpanded) {
      _animationController.value = 1.0;
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _toggleExpanded() {
    setState(() {
      _isExpanded = !_isExpanded;
      if (_isExpanded) {
        _animationController.forward();
      } else {
        _animationController.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.colors.surfaceBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          InkWell(
            onTap: _toggleExpanded,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  if (widget.icon != null) ...[
                    Icon(
                      widget.icon,
                      size: 20,
                      color: context.colors.textTertiary,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      widget.title,
                      style: AppTypography.labelLarge.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                  ),
                  RotationTransition(
                    turns: _rotationAnimation,
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: context.colors.textTertiary,
                      size: 24,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Expandable content
          SizeTransition(
            sizeFactor: _expandAnimation,
            child: Column(
              children: [
                Divider(height: 1, color: context.colors.surfaceBorder),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: widget.children
                        .map(
                          (child) => Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: child,
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
