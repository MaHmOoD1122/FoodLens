import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/ai_config.dart';
import '../repositories/allergy_repository.dart';
import '../repositories/food_repository.dart';

/// Structured error raised when calling the deployed FoodLens AI service.
///
/// Mirrors HTTP semantics:
/// - `400`: Uploaded file is not a valid image.
/// - `413`: Uploaded file exceeds 10 MB.
/// - `422`: Multipart field `"file"` missing / unprocessable.
/// - `503`: Service is not configured, unreachable, timed out, or returned 5xx.
class AiServiceException implements Exception {
  final int statusCode;
  final String message;

  const AiServiceException({
    required this.statusCode,
    required this.message,
  });

  @override
  String toString() => message;
}

class AiHealthStatus {
  final String status;
  final int classes;

  const AiHealthStatus({
    required this.status,
    required this.classes,
  });

  bool get isOk => status.toLowerCase() == 'ok';

  factory AiHealthStatus.fromJson(Map<String, dynamic> json) {
    return AiHealthStatus(
      status: (json['status'] as String?) ?? 'unknown',
      classes: (json['classes'] as num?)?.toInt() ?? 0,
    );
  }
}

class AiDishPrediction {
  final String label;
  final String name;
  final double confidence;

  const AiDishPrediction({
    required this.label,
    required this.name,
    required this.confidence,
  });

  factory AiDishPrediction.fromJson(Map<String, dynamic> json) {
    return AiDishPrediction(
      label: (json['label'] as String?)?.trim() ?? '',
      name: (json['name'] as String?)?.trim() ?? '',
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class AiPredictResponse {
  final List<AiDishPrediction> predictions;
  final bool lowConfidence;

  const AiPredictResponse({
    required this.predictions,
    required this.lowConfidence,
  });

  factory AiPredictResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['predictions'];
    final parsed = <AiDishPrediction>[];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          parsed.add(
            AiDishPrediction.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    parsed.sort((a, b) => b.confidence.compareTo(a.confidence));
    final low = (json['low_confidence'] as bool?) ??
        (parsed.isEmpty || parsed.first.confidence < 0.5);
    return AiPredictResponse(
      predictions: parsed,
      lowConfidence: low,
    );
  }
}

/// A single AI dish prediction enriched with real database lookup results.
///
/// Nutrition and allergens are NEVER fabricated: if [matchedInDatabase] is false,
/// [meal] is null and [databaseMessage] explains the missing record.
class AnalyzedMealCandidate {
  final AiDishPrediction prediction;
  final MealRecord? meal;
  final List<String> mayContainAllergens;
  final List<String> matchedUserAllergens;
  final String? databaseMessage;

  const AnalyzedMealCandidate({
    required this.prediction,
    this.meal,
    this.mayContainAllergens = const [],
    this.matchedUserAllergens = const [],
    this.databaseMessage,
  });

  bool get matchedInDatabase => meal != null;
  bool get hasVerifiedNutrition => meal?.hasVerifiedNutrition ?? false;
  bool get hasUserAllergyWarning => matchedUserAllergens.isNotEmpty;
}

class AiMealAnalysisResult {
  final List<AnalyzedMealCandidate> candidates;
  final bool lowConfidence;
  final String profileNote;

  const AiMealAnalysisResult({
    required this.candidates,
    required this.lowConfidence,
    required this.profileNote,
  });
}

/// Single module responsible for calling the deployed FoodLens AI FastAPI service.
///
/// Reads `AI_SERVICE_URL` and `AI_TIMEOUT_MS` from [AiConfig] (never hardcoded).
/// Uploads the original image unchanged in the multipart field named `"file"`.
class FoodLensAiService {
  FoodLensAiService({
    http.Client? httpClient,
    FoodRepository? foodRepository,
    AllergyRepository? allergyRepository,
    this._baseUrlOverride,
    this._timeoutOverride,
  })  : _client = httpClient ?? http.Client(),
        _foodRepo = foodRepository ?? FoodRepository(),
        _allergyRepo = allergyRepository ?? AllergyRepository();

  final http.Client _client;
  final FoodRepository _foodRepo;
  final AllergyRepository _allergyRepo;
  final String? _baseUrlOverride;
  final Duration? _timeoutOverride;

  String get _baseUrl {
    final raw = (_baseUrlOverride ?? AiConfig.baseUrl).trim();
    if (raw.endsWith('/')) {
      return raw.substring(0, raw.length - 1);
    }
    return raw;
  }

  Duration get _timeout => _timeoutOverride ?? AiConfig.timeout;

  Uri _uri(String path) {
    final base = _baseUrl;
    if (base.isEmpty) {
      throw const AiServiceException(
        statusCode: 503,
        message:
            'AI service URL is not configured. Run the app with --dart-define-from-file=.env.',
      );
    }
    return Uri.parse('$base$path');
  }

  /// Calls `GET {AI_SERVICE_URL}/health`.
  Future<AiHealthStatus> checkHealth() async {
    try {
      final response = await _client.get(_uri('/health')).timeout(_timeout);
      if (response.statusCode != 200) {
        throw const AiServiceException(
          statusCode: 503,
          message: 'AI recognition service health check failed.',
        );
      }
      final body = jsonDecode(response.body);
      if (body is! Map) {
        throw const AiServiceException(
          statusCode: 503,
          message: 'AI recognition service returned an invalid health response.',
        );
      }
      return AiHealthStatus.fromJson(Map<String, dynamic>.from(body));
    } on AiServiceException {
      rethrow;
    } on TimeoutException {
      throw const AiServiceException(
        statusCode: 503,
        message: 'AI recognition service timed out. Please try again.',
      );
    } on SocketException {
      throw const AiServiceException(
        statusCode: 503,
        message: 'AI recognition service is unreachable. Check your connection.',
      );
    } on http.ClientException {
      throw const AiServiceException(
        statusCode: 503,
        message: 'Could not reach the AI recognition service.',
      );
    }
  }

  /// Sends the original image file unmodified to `POST {AI_SERVICE_URL}/predict`
  /// as `multipart/form-data` with exact field name `"file"`.
  Future<AiPredictResponse> predictImage(String imagePath) async {
    final file = File(imagePath);
    if (!await file.exists()) {
      throw const AiServiceException(
        statusCode: 400,
        message: 'Selected image file could not be found.',
      );
    }

    final size = await file.length();
    if (size <= 0) {
      throw const AiServiceException(
        statusCode: 400,
        message: 'Selected file is empty or not a valid image.',
      );
    }
    if (size > AiConfig.maxImageBytes) {
      throw const AiServiceException(
        statusCode: 413,
        message: 'Image is larger than the 10 MB limit. Please choose a smaller photo.',
      );
    }

    final endpoint = _uri('/predict');

    // Retry once on timeout, 502, or 503 (e.g., cold-starting free server).
    for (var attempt = 0; attempt < 2; attempt++) {
      final isLastAttempt = attempt == 1;
      try {
        // Do NOT resize, crop, normalize, or manually set Content-Type/boundary.
        final request = http.MultipartRequest('POST', endpoint);
        request.files.add(await http.MultipartFile.fromPath('file', file.path));

        final streamed = await _client.send(request).timeout(_timeout);
        final response =
            await http.Response.fromStream(streamed).timeout(_timeout);

        if ((response.statusCode == 502 || response.statusCode == 503) &&
            !isLastAttempt) {
          continue;
        }

        return _parsePredictResponse(response);
      } on AiServiceException {
        rethrow;
      } on TimeoutException {
        if (!isLastAttempt) continue;
        throw const AiServiceException(
          statusCode: 503,
          message: 'AI recognition service timed out. Please try again.',
        );
      } on SocketException {
        if (!isLastAttempt) continue;
        throw const AiServiceException(
          statusCode: 503,
          message:
              'AI recognition service is unavailable. Please try again later.',
        );
      } on http.ClientException {
        if (!isLastAttempt) continue;
        throw const AiServiceException(
          statusCode: 503,
          message: 'AI recognition service request failed. Please try again.',
        );
      }
    }

    throw const AiServiceException(
      statusCode: 503,
      message: 'AI recognition service is currently unavailable. Please try again.',
    );
  }

  AiPredictResponse _parsePredictResponse(http.Response response) {
    final code = response.statusCode;
    if (code == 200) {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) {
        throw const AiServiceException(
          statusCode: 503,
          message: 'AI recognition service returned an invalid response.',
        );
      }
      return AiPredictResponse.fromJson(Map<String, dynamic>.from(decoded));
    }

    if (code == 400) {
      throw const AiServiceException(
        statusCode: 400,
        message: 'The uploaded file is not a valid image.',
      );
    }
    if (code == 413) {
      throw const AiServiceException(
        statusCode: 413,
        message: 'Image exceeds the 10 MB maximum size limit.',
      );
    }
    if (code == 422) {
      throw const AiServiceException(
        statusCode: 422,
        message: 'Image upload field "file" was missing or invalid.',
      );
    }

    throw const AiServiceException(
      statusCode: 503,
      message: 'AI recognition service is currently unavailable. Please try again.',
    );
  }

  /// Calls the AI service for 3 dish predictions, then enriches each prediction
  /// from our own Supabase database by `label` without fabricating missing values.
  ///
  /// NEVER saves a meal automatically — the caller must obtain user confirmation.
  Future<AiMealAnalysisResult> analyzeMeal({
    required String imagePath,
    String? userId,
  }) async {
    final predict = await predictImage(imagePath);

    List<UserAllergyRecord> userAllergies = const [];
    if (userId != null && userId.isNotEmpty) {
      try {
        userAllergies = await _allergyRepo.getUserAllergies(userId);
      } catch (_) {
        // Proceed without user allergy enrichment rather than discarding predictions.
      }
    }

    final candidates = <AnalyzedMealCandidate>[];
    for (final pred in predict.predictions) {
      MealRecord? meal;
      try {
        meal = await _foodRepo.findMealByLabel(pred.label);
      } catch (_) {
        meal = null;
      }

      if (meal == null) {
        candidates.add(
          AnalyzedMealCandidate(
            prediction: pred,
            databaseMessage:
                'Not found in our database for label "${pred.label}". Nutrition and allergen details are unavailable.',
          ),
        );
        continue;
      }

      final mayContain = meal.allergens;
      final matchedUser = <String>[];
      for (final ua in userAllergies) {
        final target = ua.allergenName.trim().toLowerCase();
        if (target.isEmpty) continue;
        final hit = mayContain.any(
          (a) =>
              a.trim().toLowerCase() == target ||
              a.toLowerCase().contains(target),
        );
        if (hit && !matchedUser.contains(ua.allergenName)) {
          matchedUser.add(ua.allergenName);
        }
      }

      candidates.add(
        AnalyzedMealCandidate(
          prediction: pred,
          meal: meal,
          mayContainAllergens: mayContain,
          matchedUserAllergens: matchedUser,
          databaseMessage: meal.hasVerifiedNutrition
              ? null
              : 'Found in database, but nutritional values are not verified yet.',
        ),
      );
    }

    final profileNote = userAllergies.isEmpty
        ? 'No Allergies Configured'
        : 'Allergies: ${userAllergies.map((a) => a.allergenName).join(', ')}';

    return AiMealAnalysisResult(
      candidates: candidates,
      lowConfidence: predict.lowConfidence,
      profileNote: profileNote,
    );
  }
}
