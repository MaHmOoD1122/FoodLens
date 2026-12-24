import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../config/supabase_config.dart';
import '../../repositories/doctor_repository.dart';
import '../../services/allergen_scan_service.dart';
import '../../services/foodlens_ai_service.dart';
import '../../services/local_auth_service.dart';
import '../../state.dart';
import '../../theme.dart';
import 'allergy_alert_screen.dart';
import 'analysis_screen.dart';
import 'food_search.dart';

class ScannerScreen extends StatefulWidget {
  final VoidCallback? onClose;

  const ScannerScreen({super.key, this.onClose});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  CameraController? _cam;
  String? _error;
  XFile? _picked;
  bool _isEvaluating = false;

  final AllergenScanService _scanService = AllergenScanService();
  final FoodLensAiService _aiService = FoodLensAiService();

  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cams = await availableCameras();
      if (cams.isEmpty) {
        if (mounted) setState(() => _error = 'No camera found on this device');
        return;
      }
      final back = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cams.first,
      );
      final ctrl = CameraController(
        back,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _cam = ctrl;
        _error = null;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e.code.contains('Denied')
            ? 'Camera permission denied. Enable it from system settings.'
            : (e.description ?? 'Camera error'),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final c = _cam;
    if (c == null || !c.value.isInitialized) return;
    if (state == AppLifecycleState.inactive) {
      setState(() => _cam = null);
      c.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scan.dispose();
    _cam?.dispose();
    super.dispose();
  }

  Future<void> _capture() async {
    if (_isEvaluating) return;
    final picked = _picked;
    if (picked != null) {
      await _onImage(picked.path);
      return;
    }
    final c = _cam;
    if (c == null || !c.value.isInitialized || c.value.isTakingPicture) return;
    HapticFeedback.mediumImpact();
    final file = await c.takePicture();
    if (!mounted) return;
    await _onImage(file.path);
  }

  Future<void> _persistMealLog(
    ScanEvaluationResult result, {
    required bool allergyWarning,
  }) async {
    final meal = result.meal;
    final kcal = meal.calories ?? 0;
    if (kcal <= 0) {
      throw StateError(
        'Cannot log "${meal.mealName}" because nutritional analysis returned 0 kcal or is unverified.',
      );
    }

    await app.logMealForCurrentUser(
      title: meal.mealName,
      mealType: meal.mealType,
      mealId: meal.mealId,
      scanId: result.scanId,
      grams: meal.portionGrams,
      kcal: meal.calories,
      proteinG: meal.proteinG,
      carbsG: meal.carbsG,
      fatsG: meal.fatsG,
      hasAllergyWarning: allergyWarning,
      imagePath: meal.imageAsset.isNotEmpty ? meal.imageAsset : null,
    );

    // Notify connected doctor if user logs a meal with an allergy conflict.
    if (allergyWarning) {
      final userId = LocalAuthService.instance.currentUser?.id;
      if (userId != null) {
        try {
          final doc = await DoctorRepository().getMyActiveDoctor();
          if (doc != null) {
            await DoctorRepository().createPatientAlert(
              patientId: userId,
              doctorId: doc.doctorId,
              scanId: result.scanId,
              alertType: 'allergy',
              title: 'ALLERGEN LOGGED: ${result.matchedAllergens.join(', ')}',
              detail:
                  'Patient logged "${meal.mealName}" containing flagged allergens: ${result.matchedAllergens.join(', ')}.',
            );
          }
        } catch (_) {
          // Non-blocking alert creation
        }
      }
    }
  }

  Future<void> _presentResult(ScanEvaluationResult result,
      {String? overrideImage}) async {
    final meal = result.meal;
    final effectiveImage = overrideImage ?? meal.imageAsset;

    if (result.hasAllergyConflict) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AllergyAlertScreen(
            imageAsset: meal.imageAsset,
            dishName: meal.dishName,
            matchPercent: meal.matchPercent ?? 0,
            allergenTag: result.matchedAllergens.first,
            allergenNames: result.matchedAllergens.join(' & '),
            ingredients: result.criticalIngredients.isNotEmpty
                ? result.criticalIngredients
                : meal.ingredients,
            mealName: meal.mealName,
            mealType: meal.mealType,
            calories: meal.calories,
            protein: meal.proteinG,
            carbs: meal.carbsG,
            fat: meal.fatsG,
            isEstimate: meal.isEstimate,
            accuracy: meal.accuracy ?? 0,
            profileNote: result.profileNote,
            onRescan: () {
              Navigator.of(context).pop();
              setState(() => _picked = null);
            },
            onLogAnyway: (meal.calories ?? 0) > 0
                ? () async {
                    try {
                      await _persistMealLog(result, allergyWarning: true);
                      if (!mounted) return;
                      Navigator.of(context).pop();
                      _snack('${meal.mealName} logged with allergy warning');
                    } catch (e) {
                      if (!mounted) return;
                      _snack(SupabaseConfig.formatError(e));
                    }
                  }
                : () {
                    if (!mounted) return;
                    _snack(
                      'Cannot log "${meal.mealName}" with 0 kcal or unverified nutrition.',
                    );
                  },
          ),
        ),
      );
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AnalysisScreen(
            imageAsset: effectiveImage,
            dishName: meal.dishName,
            matchPercent: (meal.matchPercent ?? 0).round(),
            calories: meal.calories,
            portionGrams: meal.portionGrams,
            proteinG: meal.proteinG,
            carbsG: meal.carbsG,
            fatsG: meal.fatsG,
            isEstimate: meal.isEstimate,
            mayContainAllergens: meal.mayContainAllergens,
            insight: meal.insight,
            onRetake: () {
              Navigator.of(context).pop();
              setState(() => _picked = null);
            },
            onLog: (meal.calories ?? 0) > 0
                ? () async {
                    try {
                      await _persistMealLog(result, allergyWarning: false);
                      if (!mounted) return;
                      Navigator.of(context).pop();
                      _snack('${meal.dishName} logged to diary');
                    } catch (e) {
                      if (!mounted) return;
                      _snack(SupabaseConfig.formatError(e));
                    }
                  }
                : () {
                    if (!mounted) return;
                    _snack(
                      'Cannot log "${meal.dishName}" with 0 kcal or unverified nutrition.',
                    );
                  },
          ),
        ),
      );
    }
  }

  Future<void> _onImage(String path) async {
    if (_isEvaluating) return;
    setState(() => _isEvaluating = true);

    try {
      final userId = LocalAuthService.instance.currentUser?.id;
      final analysis = await _aiService.analyzeMeal(
        imagePath: path,
        userId: userId,
      );
      if (!mounted) return;

      // Never auto-save the first prediction: require explicit user confirmation.
      final confirmed = await _showPredictionConfirmationSheet(analysis);
      if (confirmed == null || !mounted) return;

      final pred = confirmed.prediction;
      final meal = confirmed.meal;
      final mayContainText = confirmed.mayContainAllergens.isNotEmpty
          ? ' May contain: ${confirmed.mayContainAllergens.join(', ')}.'
          : ' Allergen info not verified in database — check ingredients carefully.';

      final insight = meal != null
          ? '${(meal.insight ?? '').trim()}$mayContainText'.trim()
          : (confirmed.databaseMessage ??
              'This dish ("${pred.name}") is not in our database yet. No nutrition values were estimated.') +
              mayContainText;

      final result = ScanEvaluationResult(
        meal: ScannedMealData(
          id: meal != null ? 'meal_${meal.mealId}' : 'ai_${pred.label}',
          mealId: meal?.mealId,
          dishName: meal?.dishName.isNotEmpty == true ? meal!.dishName : pred.name,
          mealName: meal?.mealName.isNotEmpty == true ? meal!.mealName : pred.name,
          mealType: meal?.mealType ?? 'Meal',
          imageAsset: path,
          matchPercent: pred.confidence * 100,
          accuracy: (pred.confidence * 100).round(),
          portionGrams: meal?.portionGrams?.round(),
          calories: meal?.calories?.round(),
          proteinG: meal?.proteinG?.round(),
          carbsG: meal?.carbsG?.round(),
          fatsG: meal?.fatsG?.round(),
          isEstimate: meal?.isEstimate ?? false,
          mayContainAllergens: confirmed.mayContainAllergens,
          ingredients: meal?.ingredients ?? const [],
          insight: insight,
        ),
        matchedAllergens: confirmed.matchedUserAllergens,
        criticalIngredients: confirmed.matchedUserAllergens,
        profileNote: analysis.profileNote,
      );

      await _presentResult(result, overrideImage: path);
    } on AiServiceException catch (e) {
      if (mounted) _snack(e.message);
    } catch (e) {
      if (mounted) _snack(SupabaseConfig.formatError(e));
    } finally {
      if (mounted) setState(() => _isEvaluating = false);
    }
  }

  Future<AnalyzedMealCandidate?> _showPredictionConfirmationSheet(
    AiMealAnalysisResult analysis,
  ) {
    return showModalBottomSheet<AnalyzedMealCandidate>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Confirm your dish', style: ts(18, w: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(
                'Select the correct dish before viewing details or logging.',
                style: ts(12, color: C.sub),
              ),
              if (analysis.lowConfidence) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: C.orangeTint,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.warning_amber_rounded,
                        color: C.orange,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Low confidence prediction — please verify carefully or search manually.',
                          style: ts(11.5, w: FontWeight.w600, color: C.orangeDark),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              for (final candidate in analysis.candidates) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => Navigator.of(ctx).pop(candidate),
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: C.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: candidate.hasUserAllergyWarning
                            ? C.redAlertBorder
                            : C.cardBorder,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                candidate.prediction.name.isNotEmpty
                                    ? candidate.prediction.name
                                    : candidate.prediction.label,
                                style: ts(14, w: FontWeight.w800),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: C.greenTint,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${(candidate.prediction.confidence * 100).toStringAsFixed(1)}%',
                                style: ts(
                                  11,
                                  w: FontWeight.w700,
                                  color: C.greenDeep,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (candidate.matchedInDatabase &&
                            candidate.meal?.calories != null) ...[
                          Text(
                            '${candidate.meal!.calories!.round()} kcal'
                            '${candidate.meal!.portionGrams != null ? ' · ${candidate.meal!.portionGrams!.round()} g' : ''}'
                            '${candidate.meal!.isEstimate ? ' (estimate)' : ''}',
                            style: ts(11.5, w: FontWeight.w600, color: C.text),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'P ${candidate.meal!.proteinG != null ? '${candidate.meal!.proteinG!.round()}g' : 'N/A'}'
                            ' · C ${candidate.meal!.carbsG != null ? '${candidate.meal!.carbsG!.round()}g' : 'N/A'}'
                            ' · F ${candidate.meal!.fatsG != null ? '${candidate.meal!.fatsG!.round()}g' : 'N/A'}'
                            ' · Label: ${candidate.prediction.label}',
                            style: ts(11, color: C.sub),
                          ),
                        ] else
                          Text(
                            'Not available · Label: ${candidate.prediction.label}',
                            style: ts(11, color: C.orangeDark),
                          ),
                        if (candidate.mayContainAllergens.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'May contain: ${candidate.mayContainAllergens.join(', ')}',
                            style: ts(
                              11,
                              w: FontWeight.w600,
                              color: candidate.hasUserAllergyWarning
                                  ? C.red
                                  : C.subDark,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _openSearch();
                      },
                      style: FilledButton.styleFrom(backgroundColor: C.brand),
                      child: const Text('Search instead'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _pickFromGallery() async {
    try {
      final f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
      if (f != null && mounted) setState(() => _picked = f);
    } catch (_) {
      if (mounted) _snack('Could not open the gallery');
    }
  }

  Future<void> _openSearch() async {
    final food = await showModalBottomSheet<FoodItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const FoodSearchSheet(),
    );
    if (food == null || !mounted || _isEvaluating) return;

    setState(() => _isEvaluating = true);
    try {
      final result = await _scanService.evaluateMealFromDatabase(
        name: food.name,
        mealId: food.mealId,
        calories: food.kcal,
        portionGrams: food.portionGrams,
        proteinG: food.proteinG,
        carbsG: food.carbsG,
        fatsG: food.fatsG,
        isEstimate: food.isEstimate,
        knownAllergens: food.allergens,
        ingredients: food.ingredients,
        mealType: food.mealId != null ? 'Database Meal' : 'Food Item',
        imageAsset: food.imagePath,
        insight: food.insight,
      );
      if (!mounted) return;
      await _presentResult(result);
    } catch (e) {
      if (mounted) _snack(SupabaseConfig.formatError(e));
    } finally {
      if (mounted) setState(() => _isEvaluating = false);
    }
  }

  Widget _preview() {
    final picked = _picked;
    if (picked != null) {
      return Image.file(
        File(picked.path),
        fit: BoxFit.cover,
        width: double.infinity,
        height: double.infinity,
      );
    }
    final c = _cam;
    if (c == null || !c.value.isInitialized) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F1B2D), Color(0xFF1C2B3C)],
          ),
        ),
      );
    }
    final s = c.value.previewSize!;
    return ClipRect(
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: s.height,
            height: s.width,
            child: CameraPreview(c),
          ),
        ),
      ),
    );
  }

  void _handleClose() {
    if (widget.onClose != null) {
      widget.onClose!();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            _preview(),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: .55),
                    Colors.black.withValues(alpha: .15),
                    Colors.black.withValues(alpha: .25),
                    Colors.black.withValues(alpha: .72),
                  ],
                  stops: const [0, .3, .6, 1],
                ),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Reserve space for top bar, instructions/error banner, and bottom controls
                  // so smaller screens never hit a bottom RenderFlex overflow.
                  final reservedH = (_error != null && _picked == null ? 290.0 : 240.0) +
                      (_picked != null ? 36.0 : 0.0);
                  final maxFrameH = (constraints.maxHeight - reservedH).clamp(140.0, w * 0.68);
                  final frameW = (w * 0.76).clamp(180.0, 340.0);
                  final frameH = (frameW * 0.85).clamp(140.0, maxFrameH);

                  return Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Row(
                          children: [
                            _circleBtn(
                              LucideIcons.x,
                              _handleClose,
                            ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .45),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: .12),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: C.neon,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                _isEvaluating
                                    ? 'CHECKING ALLERGENS...'
                                    : 'AI LENS ACTIVE',
                                style: ts(
                                  9.5,
                                  w: FontWeight.w800,
                                  color: Colors.white,
                                  ls: .8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(flex: 2),
                  SizedBox(
                    width: frameW,
                    height: frameH,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: Size(frameW, frameH),
                          painter: _BracketPainter(),
                        ),
                        AnimatedBuilder(
                          animation: _scan,
                          builder: (_, __) => Positioned(
                            top:
                                16 +
                                (frameH - 32) *
                                    Curves.easeInOut.transform(_scan.value),
                            left: 16,
                            right: 16,
                            child: Container(
                              height: 2,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.transparent,
                                    C.neon.withValues(alpha: .9),
                                    Colors.transparent,
                                  ],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: C.neon.withValues(alpha: .5),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: .6),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: C.neon,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _isEvaluating ? 'ANALYZING...' : 'DETECTING...',
                                style: ts(
                                  10,
                                  w: FontWeight.w800,
                                  color: C.neon,
                                  ls: .8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        Text(
                          'Point your camera at the food to analyze',
                          textAlign: TextAlign.center,
                          style: ts(
                            13.5,
                            w: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Auto-recognizing ingredients & macros',
                          textAlign: TextAlign.center,
                          style: ts(11, color: Colors.white70),
                        ),
                        if (_error != null && _picked == null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: .65),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.amber.withValues(alpha: .4),
                              ),
                            ),
                            child: Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: ts(10.5, color: Colors.amberAccent),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: _picked == null
                        ? const SizedBox(height: 22)
                        : Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: GestureDetector(
                              onTap: () => setState(() => _picked = null),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: .55),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: .15),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      LucideIcons.x,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Back to camera',
                                      style: ts(
                                        10.5,
                                        w: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                  const Spacer(flex: 3),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _circleBtn(
                          LucideIcons.image,
                          _pickFromGallery,
                          size: 46,
                        ),
                        GestureDetector(
                          onTap: _capture,
                          child: Container(
                            width: 78,
                            height: 78,
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: .35),
                                width: 2,
                              ),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                color: C.green,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: C.green.withValues(alpha: .5),
                                    blurRadius: 18,
                                  ),
                                ],
                              ),
                              child: _isEvaluating
                                  ? const Padding(
                                      padding: EdgeInsets.all(22),
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.5,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      LucideIcons.utensils,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                            ),
                          ),
                        ),
                        _circleBtn(LucideIcons.search, _openSearch, size: 46),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleBtn(
    IconData icon,
    VoidCallback onTap, {
    double size = 38,
    bool active = false,
  }) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .45),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withValues(alpha: .12)),
      ),
      child: Icon(icon, color: active ? C.neon : Colors.white, size: size * .5),
    ),
  );
}

class _BracketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = C.neon
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    const len = 28.0;
    const r = 16.0;
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(len, 0)
      ..moveTo(w - len, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, len)
      ..moveTo(w, h - len)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(w - len, h)
      ..moveTo(len, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, h - len);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(_) => false;
}
