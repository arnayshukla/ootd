import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import 'trip_results_screen.dart';

class TripInputScreen extends ConsumerStatefulWidget {
  const TripInputScreen({super.key});

  @override
  ConsumerState<TripInputScreen> createState() => _TripInputScreenState();
}

class _TripInputScreenState extends ConsumerState<TripInputScreen> {
  final _formKey = GlobalKey<FormState>();
  final _destinationController = TextEditingController();
  final _occasionController = TextEditingController();
  final _instructionsController = TextEditingController();

  DateTimeRange? _selectedDateRange;

  @override
  void dispose() {
    _destinationController.dispose();
    _occasionController.dispose();
    _instructionsController.dispose();
    super.dispose();
  }

  Future<void> _selectDateRange() async {
    final now = DateTime.now();
    final initialDateRange =
        _selectedDateRange ??
        DateTimeRange(start: now, end: now.add(const Duration(days: 3)));

    final picked = await showDateRangePicker(
      context: context,
      firstDate: now.subtract(
        const Duration(days: 1),
      ), // Allow today or slight past
      lastDate: now.add(const Duration(days: 365)),
      initialDateRange: initialDateRange,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: context.accentColor,
              onPrimary: context.colors.surface,
              surface: context.colors.surface,
              onSurface: context.colors.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != _selectedDateRange) {
      setState(() {
        _selectedDateRange = picked;
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDateRange == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a date range for your trip'),
        ),
      );
      return;
    }

    // Format dates for the LLM
    final startDateStr =
        '${_selectedDateRange!.start.year}-${_selectedDateRange!.start.month.toString().padLeft(2, '0')}-${_selectedDateRange!.start.day.toString().padLeft(2, '0')}';
    final endDateStr =
        '${_selectedDateRange!.end.year}-${_selectedDateRange!.end.month.toString().padLeft(2, '0')}-${_selectedDateRange!.end.day.toString().padLeft(2, '0')}';

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TripResultsScreen(
          destination: _destinationController.text.trim(),
          occasion: _occasionController.text.trim(),
          startDate: startDateStr,
          endDate: endDateStr,
          customInstructions: _instructionsController.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Determine gradient colors based on theme, similar to GenerateOutfitScreen
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topColor = isDark
        ? context.colors.background
        : context.colors.surfaceLight;
    final bottomColor = context.colors.background;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Pack for a Trip'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [topColor, bottomColor],
            stops: const [0.0, 0.4],
          ),
        ),
        child: SafeArea(
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                _buildHeaderIcon(context),
                const SizedBox(height: 32),

                // Destination Input
                Text(
                  'Where are you going?',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _destinationController,
                  decoration: _inputDecoration(
                    context,
                    'e.g. Paris, France or Tokyo',
                  ),
                  validator: (value) => value?.trim().isEmpty == true
                      ? 'Destination is required'
                      : null,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 24),

                // Date Range Picker
                Text(
                  'When is the trip?',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                InkWell(
                  onTap: _selectDateRange,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    decoration: BoxDecoration(
                      color: context.colors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.colors.surfaceBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _selectedDateRange == null
                              ? 'Select dates'
                              : '${DateFormat('dd-MMM').format(_selectedDateRange!.start)} to ${DateFormat('dd-MMM').format(_selectedDateRange!.end)}',
                          style: AppTypography.bodyLarge.copyWith(
                            color: _selectedDateRange == null
                                ? context.colors.textTertiary
                                : context.colors.textPrimary,
                          ),
                        ),
                        Icon(
                          Icons.calendar_month_outlined,
                          color: context.accentColor,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // Occasion Input
                Text(
                  'What are your main activities?',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _occasionController,
                  decoration: _inputDecoration(
                    context,
                    'e.g. Sightseeing, dinners, hiking',
                  ),
                  validator: (value) => value?.trim().isEmpty == true
                      ? 'Activities are required'
                      : null,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 24),

                // Special Instructions Input
                Text(
                  'Any special requirements?',
                  style: AppTypography.titleMedium.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Optional. Mention specific items you want included or excluded.',
                  style: AppTypography.bodySmall.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _instructionsController,
                  decoration: _inputDecoration(
                    context,
                    'e.g. Must pack my red dress',
                  ).copyWith(alignLabelWithHint: true),
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.done,
                ),

                const SizedBox(height: 48),

                // Action Button
                ElevatedButton(
                  onPressed: _submit,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Start Packing'),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderIcon(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: context.accentColor.withValues(alpha: 0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.flight_takeoff, size: 48, color: context.accentColor),
      ),
    );
  }

  InputDecoration _inputDecoration(BuildContext context, String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: context.colors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.colors.surfaceBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.colors.surfaceBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.accentColor, width: 2),
      ),
    );
  }
}
