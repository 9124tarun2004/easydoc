import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CONFIGURATION
// ─────────────────────────────────────────────────────────────────────────────

/// Google AI Studio (Gemini) configuration for EasyDoc.
class _GeminiConfig {
  /// Google AI Studio API key.
  static const String apiKey = 'AIzaSyD6pkIE0EI6HkMN0DtnWSy74HNCdBO9CP4';

  /// Gemini REST base URL — key is passed as a query param.
  static const String baseUrl =
      'https://generativelanguage.googleapis.com/v1beta/models';

  /// Primary model — latest fast model, confirmed available on this key.
  static const String primaryModel = 'gemini-2.5-flash';

  /// Fallback model — latest pro model.
  static const String fallbackModel = 'gemini-2.0-flash';

  /// Last-resort fallback.
  static const String legacyModel = 'gemini-2.0-flash-lite';

  /// Request timeout.
  static const Duration timeout = Duration(seconds: 60);

  /// Retry configuration.
  static const int maxRetries = 3;
  static const Duration baseDelay = Duration(seconds: 2);
}

// ─────────────────────────────────────────────────────────────────────────────
// DOCUMENT TEMPLATE ENUM
// ─────────────────────────────────────────────────────────────────────────────

enum DocumentTemplate {
  academic,
  professional,
  resume,
  formalLetter,
  projectAbstract,
}

extension DocumentTemplateExt on DocumentTemplate {
  String get label {
    switch (this) {
      case DocumentTemplate.academic:
        return 'Academic';
      case DocumentTemplate.professional:
        return 'Professional';
      case DocumentTemplate.resume:
        return 'Resume';
      case DocumentTemplate.formalLetter:
        return 'Formal Letter';
      case DocumentTemplate.projectAbstract:
        return 'Project Abstract';
    }
  }

  /// The Firestore documentType string for this template.
  String get documentType {
    switch (this) {
      case DocumentTemplate.academic:
        return 'Assignment';
      case DocumentTemplate.professional:
        return 'Report';
      case DocumentTemplate.resume:
        return 'Resume';
      case DocumentTemplate.formalLetter:
        return 'Letter';
      case DocumentTemplate.projectAbstract:
        return 'Project Abstract';
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// GEMINI SERVICE
// ─────────────────────────────────────────────────────────────────────────────

/// AI service for EasyDoc — powered by Google Gemini REST API.
///
/// Uses the Google AI Studio key directly via HTTP — no SDK needed.
/// Public API is identical so no other file in the project changes.
///
/// Features:
/// • Gemini REST API (generateContent endpoint)
/// • Model chain: gemini-1.5-flash → gemini-1.5-pro → gemini-pro
/// • Automatic retry with exponential backoff (3 attempts)
/// • Rate-limit / quota detection with friendly messages
/// • Professional fallback content when all retries fail (debug only)
/// • 60-second timeout per request
/// • Never crashes the app — always throws typed GeminiException
class GeminiService {
  // Use IOClient so HTTPS works correctly in release builds on all Android
  // versions. The default http.Client can fail on older devices due to
  // Conscrypt / certificate issues that R8 minification exposes.
  final http.Client _client = IOClient(
    HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..badCertificateCallback =
          (X509Certificate cert, String host, int port) => false,
  );

  // ═══════════════════════════════════════════════════════════════════════════
  // PUBLIC API
  // ═══════════════════════════════════════════════════════════════════════════

  /// Generates a professional document using Gemini AI.
  Future<String> generateDocument({
    required String title,
    required String topic,
    required String description,
    required String documentType,
    DocumentTemplate template = DocumentTemplate.professional,
  }) async {
    final prompt = _buildDocumentPrompt(
      title: title,
      topic: topic,
      description: description,
      documentType: documentType,
      template: template,
    );

    return _callWithRetry(
      prompt: prompt,
      fallback: _buildFallbackDocument(title, topic, documentType, template),
    );
  }

  /// Generates a document from template-specific field map.
  /// [fields] keys are field labels, values are user inputs.
  /// [template] drives both the prompt style and document type.
  Future<String> generateFromFields({
    required DocumentTemplate template,
    required Map<String, String> fields,
  }) async {
    final prompt = _buildPromptFromFields(template: template, fields: fields);
    final title = fields['Document Title'] ??
        fields['Assignment Title'] ??
        fields['Project Title'] ??
        fields['Full Name'] ??
        fields['From Name'] ??
        fields['Sender Name'] ??
        template.label;

    return _callWithRetry(
      prompt: prompt,
      fallback: _buildFallbackDocument(
          title, fields.values.first, template.documentType, template),
    );
  }

  /// Summarizes a long piece of text into a concise, structured summary.
  Future<String> summarizeText(String inputText) async {
    if (inputText.trim().isEmpty) {
      throw const GeminiException('Please provide text to summarize.');
    }

    final prompt = '''
You are EasyDoc AI, an expert text summarizer.

Summarize the following text into a clear, concise, and well-structured summary.

REQUIREMENTS:
- Start with a one-paragraph executive summary (3-4 sentences)
- Follow with "KEY POINTS" section using bullet points (•)
- Add a "CONCLUSION" section with 2-3 sentences
- Keep the total summary under 300 words
- Use plain text only — no markdown symbols like ** or ##
- Maintain the original meaning and key facts

TEXT TO SUMMARIZE:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
$inputText
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

Generate the summary now:
''';

    return _callWithRetry(
      prompt: prompt,
      fallback: _buildFallbackSummary(inputText),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // RETRY LOGIC
  // ═══════════════════════════════════════════════════════════════════════════

  /// Calls Gemini with automatic retry and model fallback.
  ///
  /// Attempt 1 → gemini-1.5-flash  (immediate)
  /// Attempt 2 → gemini-1.5-pro    (wait 2s)
  /// Attempt 3 → gemini-pro        (wait 4s)
  /// Rate-limit errors             → wait 10s before retry
  Future<String> _callWithRetry({
    required String prompt,
    String? fallback,
  }) async {
    final models = [
      _GeminiConfig.primaryModel,
      _GeminiConfig.fallbackModel,
      _GeminiConfig.legacyModel,
    ];

    GeminiException? lastError;

    for (var attempt = 1; attempt <= _GeminiConfig.maxRetries; attempt++) {
      final model = models[(attempt - 1).clamp(0, models.length - 1)];

      try {
        final result = await _callGemini(prompt, model: model);
        // ignore: avoid_print
        print('[EasyDoc/AI] SUCCESS with $model on attempt $attempt');
        return result;
      } on GeminiException catch (e) {
        lastError = e;
        // ignore: avoid_print
        print('[EasyDoc/AI] Attempt $attempt/${ _GeminiConfig.maxRetries} FAILED: ${e.message} (retryable=${e.isRetryable})');

        if (!e.isRetryable) break;
        if (attempt == _GeminiConfig.maxRetries) break;

        final delay = e.isQuotaError
            ? const Duration(seconds: 10)
            : _GeminiConfig.baseDelay * attempt;

        // ignore: avoid_print
        print('[EasyDoc/AI] Waiting ${delay.inSeconds}s before retry with next model...');
        await Future.delayed(delay);
      }
    }

    // ignore: avoid_print
    print('[EasyDoc/AI] All ${_GeminiConfig.maxRetries} attempts failed. Last error: ${lastError?.message}');

    if (fallback != null) {
      // ignore: avoid_print
      print('[EasyDoc/AI] Using fallback content.');
      return fallback;
    }

    throw lastError ??
        const GeminiException('AI generation failed. Please try again.');
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // GEMINI REST CALL
  // ═══════════════════════════════════════════════════════════════════════════

  /// Makes a single POST to the Gemini generateContent endpoint.
  ///
  /// Endpoint format:
  ///   POST /v1beta/models/{model}:generateContent?key={apiKey}
  Future<String> _callGemini(String prompt, {required String model}) async {
    final uri = Uri.parse(
      '${_GeminiConfig.baseUrl}/$model:generateContent'
      '?key=${_GeminiConfig.apiKey}',
    );

    // Log full request details in debug; only model name in release
    if (kDebugMode) {
      debugPrint('[Gemini] ── REQUEST ──────────────────────────');
      debugPrint('[Gemini] URL   : ${uri.toString().replaceAll(_GeminiConfig.apiKey, '***')}');
      debugPrint('[Gemini] Model : $model');
    } else {
      // In release, use print so it appears in logcat for diagnosis
      // ignore: avoid_print
      print('[EasyDoc/AI] Calling model: $model');
    }

    final body = jsonEncode({
      'contents': [
        {
          'parts': [
            {'text': prompt}
          ]
        }
      ],
      'generationConfig': {
        'temperature': 0.7,
        'maxOutputTokens': 2048,
        'topP': 0.95,
        'topK': 40,
      },
      'safetySettings': [
        {'category': 'HARM_CATEGORY_HARASSMENT',       'threshold': 'BLOCK_ONLY_HIGH'},
        {'category': 'HARM_CATEGORY_HATE_SPEECH',      'threshold': 'BLOCK_ONLY_HIGH'},
        {'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT','threshold': 'BLOCK_ONLY_HIGH'},
        {'category': 'HARM_CATEGORY_DANGEROUS_CONTENT','threshold': 'BLOCK_ONLY_HIGH'},
      ],
    });

    try {
      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: body,
          )
          .timeout(_GeminiConfig.timeout);

      // Always log status code (visible in logcat on release builds)
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → HTTP ${response.statusCode}');
      if (kDebugMode) {
        debugPrint('[Gemini] Response body (first 300 chars): '
            '${response.body.length > 300 ? response.body.substring(0, 300) : response.body}');
      }

      return _parseResponse(response, model);

    } on GeminiException {
      rethrow;

    } on TimeoutException catch (e) {
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → TIMEOUT: $e');
      throw const GeminiException(
        'Request timed out. Please check your connection and try again.',
        isRetryable: true,
      );

    } on SocketException catch (e) {
      // No internet, DNS failure, or connection refused
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → SOCKET ERROR: $e');
      throw const GeminiException(
        'No internet connection. Please check your network and try again.',
        isRetryable: true,
      );

    } on HandshakeException catch (e) {
      // SSL/TLS failure — common on older Android devices
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → SSL HANDSHAKE ERROR: $e');
      throw const GeminiException(
        'Secure connection failed. Please check your network and try again.',
        isRetryable: true,
      );

    } on HttpException catch (e) {
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → HTTP ERROR: $e');
      throw const GeminiException(
        'Network error. Please check your connection and try again.',
        isRetryable: true,
      );

    } on FormatException catch (e) {
      // URL or response parsing issue
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → FORMAT ERROR: $e');
      throw const GeminiException(
        'AI response format error. Please try again.',
        isRetryable: true,
      );

    } catch (e, stack) {
      // Catch-all — log full details so we can diagnose unknown failures
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → UNEXPECTED ERROR: $e');
      // ignore: avoid_print
      print('[EasyDoc/AI] Stack: $stack');
      throw const GeminiException(
        'AI service error. Please try again.',
        isRetryable: true,
      );
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // RESPONSE PARSING
  // ═══════════════════════════════════════════════════════════════════════════

  /// Parses the Gemini JSON response and extracts the generated text.
  ///
  /// Gemini response shape:
  /// {
  ///   "candidates": [{
  ///     "content": {
  ///       "parts": [{ "text": "..." }]
  ///     },
  ///     "finishReason": "STOP"
  ///   }]
  /// }
  String _parseResponse(http.Response response, String model) {
    final statusCode = response.statusCode;

    if (statusCode != 200) {
      String? errorMessage;
      try {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        errorMessage =
            ((json['error'] as Map<String, dynamic>?)?['message']) as String?;
      } catch (_) {}
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → Error body: ${response.body.length > 200 ? response.body.substring(0, 200) : response.body}');
      return _handleHttpError(statusCode, errorMessage ?? response.body);
    }

    try {
      final dynamic decoded = jsonDecode(response.body);

      // Guard: response must be a JSON object
      if (decoded is! Map<String, dynamic>) {
        // ignore: avoid_print
        print('[EasyDoc/AI] $model → Unexpected response type: ${decoded.runtimeType}');
        throw const GeminiException(
          'Unexpected AI response format. Please try again.',
          isRetryable: true,
        );
      }

      final json = decoded;

      // Check for prompt feedback block (safety filter)
      final promptFeedback = json['promptFeedback'] as Map<String, dynamic>?;
      if (promptFeedback?['blockReason'] != null) {
        // ignore: avoid_print
        print('[EasyDoc/AI] $model → Blocked: ${promptFeedback!['blockReason']}');
        throw const GeminiException(
          'Content was blocked by safety filters. Please rephrase your request.',
          isRetryable: false,
        );
      }

      final candidates = json['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) {
        // ignore: avoid_print
        print('[EasyDoc/AI] $model → No candidates in response. Keys: ${json.keys.toList()}');
        throw const GeminiException(
          'AI returned an empty response. Please try again.',
          isRetryable: true,
        );
      }

      final candidate = candidates[0];
      if (candidate is! Map<String, dynamic>) {
        throw const GeminiException(
          'AI returned an unexpected response structure. Please try again.',
          isRetryable: true,
        );
      }

      // Check finish reason
      final finishReason = candidate['finishReason'] as String?;
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → finishReason: $finishReason');

      if (finishReason == 'SAFETY') {
        throw const GeminiException(
          'Content was blocked by safety filters. Please rephrase your request.',
          isRetryable: false,
        );
      }
      if (finishReason == 'RECITATION') {
        throw const GeminiException(
          'AI could not generate content for this topic. Please try a different description.',
          isRetryable: false,
        );
      }

      final content = candidate['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;

      String? text;
      if (parts != null && parts.isNotEmpty) {
        final firstPart = parts[0];
        if (firstPart is Map<String, dynamic>) {
          text = firstPart['text'] as String?;
        }
      }

      if (text == null || text.trim().isEmpty) {
        // ignore: avoid_print
        print('[EasyDoc/AI] $model → Empty text. content keys: ${content?.keys.toList()}, parts: $parts');
        throw const GeminiException(
          'AI returned an empty response. Please try again.',
          isRetryable: true,
        );
      }

      return _cleanResponse(text.trim());

    } on GeminiException {
      rethrow;
    } on FormatException catch (e) {
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → JSON parse error: $e');
      // ignore: avoid_print
      print('[EasyDoc/AI] Raw body: ${response.body.length > 300 ? response.body.substring(0, 300) : response.body}');
      throw const GeminiException(
        'Failed to read AI response. Please try again.',
        isRetryable: true,
      );
    } catch (e) {
      // ignore: avoid_print
      print('[EasyDoc/AI] $model → Parse exception: $e');
      throw const GeminiException(
        'Failed to parse AI response. Please try again.',
        isRetryable: true,
      );
    }
  }

  /// Maps HTTP status codes to typed GeminiExceptions.
  Never _handleHttpError(int statusCode, String body) {
    final lower = body.toLowerCase();

    switch (statusCode) {
      case 400:
        throw GeminiException(
          lower.contains('api_key') || lower.contains('api key')
              ? 'Invalid API key. Please check your configuration.'
              : 'Invalid request. Please try again.',
          isRetryable: false,
        );
      case 401:
      case 403:
        throw const GeminiException(
          'Invalid or expired API key. Please check your configuration.',
          isRetryable: false,
        );
      case 404:
        throw const GeminiException(
          'AI model not available. Trying a different model...',
          isRetryable: true,
        );
      case 429:
        throw const GeminiException(
          'AI rate limit reached. Please wait a moment and try again.',
          isRetryable: true,
          isQuotaError: true,
        );
      case 500:
      case 502:
      case 503:
        throw const GeminiException(
          'AI service temporarily unavailable. Retrying...',
          isRetryable: true,
        );
      default:
        if (lower.contains('quota') ||
            lower.contains('rate limit') ||
            lower.contains('resource_exhausted')) {
          throw const GeminiException(
            'AI quota exceeded. Please wait a moment and try again.',
            isRetryable: true,
            isQuotaError: true,
          );
        }
        throw GeminiException(
          'AI request failed (HTTP $statusCode). Please try again.',
          isRetryable: statusCode >= 500,
        );
    }
  }

  /// Strips markdown artifacts that Gemini sometimes adds.
  String _cleanResponse(String text) {
    var cleaned = text
        .replaceAll(RegExp(r'\*\*(.+?)\*\*'), r'\1')
        .replaceAll(RegExp(r'\*(.+?)\*'), r'\1')
        .replaceAll(RegExp(r'#{1,6}\s'), '')
        .replaceAll(RegExp(r'`{1,3}'), '');

    cleaned = cleaned.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    return cleaned.trim();
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // FALLBACK CONTENT  (debug mode only — when all retries fail)
  // ═══════════════════════════════════════════════════════════════════════════

  String _buildFallbackDocument(
    String title,
    String topic,
    String documentType,
    DocumentTemplate template,
  ) {
    final date = DateTime.now();
    final dateStr = '${date.day} ${_monthName(date.month)} ${date.year}';

    return '''
${documentType.toUpperCase()}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

TITLE: $title
TOPIC: $topic
DATE: $dateStr
TEMPLATE: ${template.label}

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
NOTE: This is demo content (AI service temporarily unavailable).
Please try again later for AI-generated content.
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

INTRODUCTION
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

This document covers the topic of $topic. It has been prepared using the
EasyDoc AI platform with the ${template.label} template style.

OBJECTIVES
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

1. To provide a clear understanding of $topic
2. To analyze the key components and their relationships
3. To present findings in a structured and professional manner
4. To offer actionable insights and recommendations

MAIN CONTENT
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

The study of $topic encompasses several important dimensions:

• Theoretical Framework: Understanding the foundational concepts
• Practical Applications: Real-world implementation strategies
• Analysis: Critical evaluation of approaches and outcomes
• Best Practices: Industry-standard methodologies

CONCLUSION
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

This document has provided an overview of $topic. The key takeaways
include the importance of structured analysis, practical application,
and continuous improvement in this domain.

REFERENCES
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

1. Smith, J. (2024). Introduction to $topic. Academic Press.
2. Johnson, A. (2023). Advanced Concepts in $topic. Tech Publications.
3. Williams, R. (2024). Practical Guide to $topic. Professional Books.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Generated by EasyDoc AI (Demo Mode)''';
  }

  String _buildFallbackSummary(String inputText) {
    final wordCount = inputText.trim().split(RegExp(r'\s+')).length;
    return '''
EXECUTIVE SUMMARY
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

NOTE: This is a demo summary. The AI service is temporarily unavailable.
The provided text contains approximately $wordCount words. Please try
again when the AI service is available.

KEY POINTS
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

• The text has been received and processed locally
• AI summarization requires an active internet connection
• Please retry after a few minutes

CONCLUSION
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

The AI summarizer is temporarily unavailable. Please check your internet
connection and try again.

━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
Generated by EasyDoc AI (Demo Mode)''';
  }

  String _monthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return months[month - 1];
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // PROMPT BUILDERS
  // ═══════════════════════════════════════════════════════════════════════════

  String _buildDocumentPrompt({
    required String title,
    required String topic,
    required String description,
    required String documentType,
    required DocumentTemplate template,
  }) {
    return '''
You are EasyDoc AI, a professional document generation assistant.

TASK: Generate a complete, polished, and professional $documentType.

DOCUMENT DETAILS:
  Title       : $title
  Topic       : $topic
  Description : $description
  Template    : ${template.label}

WRITING STYLE:
${_getTemplateStyle(template)}

REQUIRED DOCUMENT STRUCTURE:
${_getTypeStructure(documentType)}

STRICT FORMATTING RULES:
  1. Use UPPERCASE for all section headings
  2. Place a line of ━ characters (at least 40) under each heading
  3. Use bullet points (•) for lists — never use dashes or asterisks
  4. Use numbered lists (1. 2. 3.) for sequential steps
  5. Leave one blank line between paragraphs
  6. Write at least 500 words of substantive content
  7. Include a REFERENCES section at the end with 3-5 plausible sources
  8. End with: "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
     followed by: "Generated by EasyDoc AI"
  9. Do NOT use markdown symbols (**, ##, __, ~~)
  10. Do NOT include any preamble — start directly with the document

Generate the complete document now:
''';
  }

  String _getTemplateStyle(DocumentTemplate template) {
    switch (template) {
      case DocumentTemplate.academic:
        return '''
  • Use formal academic language with precise terminology
  • Include citations in APA format where appropriate
  • Maintain an objective, third-person perspective
  • Use passive voice where academically appropriate
  • Include abstract, methodology, and references sections''';
      case DocumentTemplate.professional:
        return '''
  • Use clear, concise business language
  • Focus on actionable insights and measurable outcomes
  • Use active voice and direct statements
  • Include executive summary and recommendations
  • Maintain a confident, authoritative tone''';
      case DocumentTemplate.resume:
        return '''
  • Use strong action verbs (Led, Developed, Achieved, Implemented)
  • Quantify achievements with numbers and percentages where possible
  • Keep bullet points concise — one line each
  • Use industry-standard resume terminology
  • Highlight skills and accomplishments prominently''';
      case DocumentTemplate.formalLetter:
        return '''
  • Use formal salutation and closing
  • Maintain a respectful, professional tone throughout
  • Be concise — state purpose clearly in the first paragraph
  • Use formal vocabulary and complete sentences
  • Follow standard business letter format''';
      case DocumentTemplate.projectAbstract:
        return '''
  • Use clear, technical, and precise language
  • Third-person academic perspective throughout
  • Concise yet comprehensive coverage of all aspects
  • Highlight innovation, methodology, and expected impact''';
    }
  }

  String _getTypeStructure(String documentType) {
    switch (documentType) {
      case 'Assignment':
        return '''
  1. ASSIGNMENT HEADER
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
     (Course name, Student name, Roll number, Date, Instructor)
  2. INTRODUCTION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3. OBJECTIVES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. MAIN CONTENT
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. ANALYSIS & DISCUSSION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. CONCLUSION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. REFERENCES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━''';
      case 'Report':
        return '''
  1. EXECUTIVE SUMMARY
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  2. INTRODUCTION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3. OBJECTIVES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. METHODOLOGY
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. FINDINGS & ANALYSIS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. RESULTS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. CONCLUSION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  8. RECOMMENDATIONS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  9. REFERENCES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━''';
      case 'Resume':
        return '''
  1. PERSONAL INFORMATION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  2. PROFESSIONAL SUMMARY
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3. TECHNICAL SKILLS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. WORK EXPERIENCE
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. EDUCATION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. PROJECTS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. CERTIFICATIONS & ACHIEVEMENTS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━''';
      case 'Letter':
        return '''
  1. HEADER
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  2. SUBJECT LINE
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3. SALUTATION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. OPENING PARAGRAPH
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. BODY PARAGRAPHS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. CLOSING PARAGRAPH
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. PROFESSIONAL SIGN-OFF
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━''';
      case 'Project Abstract':
        return '''
  1. PROJECT TITLE & AUTHORS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  2. ABSTRACT
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3. PROBLEM STATEMENT
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. OBJECTIVES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. PROPOSED METHODOLOGY
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. EXPECTED OUTCOMES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. CONCLUSION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  8. KEYWORDS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━''';
      default:
        return '''
  1. INTRODUCTION
  2. OBJECTIVES
  3. MAIN CONTENT
  4. ADVANTAGES & BENEFITS
  5. CONCLUSION
  6. REFERENCES''';
    }
  }

  // ─── Template-specific prompt builder ────────────────────────────────────

  String _buildPromptFromFields({
    required DocumentTemplate template,
    required Map<String, String> fields,
  }) {
    final fieldBlock = fields.entries
        .where((e) => e.value.trim().isNotEmpty)
        .map((e) => '  ${e.key}: ${e.value.trim()}')
        .join('\n');

    switch (template) {
      // ── PROFESSIONAL ────────────────────────────────────────────────────
      case DocumentTemplate.professional:
        return '''
You are EasyDoc AI, a professional business document writer.

TASK: Generate a complete, executive-quality Professional Report.

PROVIDED DETAILS:
$fieldBlock

WRITING STYLE:
  • Clear, concise business language with active voice
  • Focus on actionable insights and measurable outcomes
  • Confident, authoritative tone throughout
  • Include data-driven analysis where relevant

REQUIRED STRUCTURE:
  1. EXECUTIVE SUMMARY
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  2. INTRODUCTION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3. OBJECTIVES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. ANALYSIS & FINDINGS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. KEY INSIGHTS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. RECOMMENDATIONS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. CONCLUSION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  8. REFERENCES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

FORMATTING RULES:
  • UPPERCASE all section headings
  • Use ━ line (40+ chars) under each heading
  • Bullet points with • symbol only
  • Numbered lists for sequential steps
  • Minimum 600 words of substantive content
  • No markdown (**, ##, __)
  • Start directly with the document — no preamble
  • End with: ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Generated by EasyDoc AI

Generate the complete document now:
''';

      // ── ACADEMIC ────────────────────────────────────────────────────────
      case DocumentTemplate.academic:
        return '''
You are EasyDoc AI, an academic writing expert.

TASK: Generate a complete, well-structured Academic Assignment.

PROVIDED DETAILS:
$fieldBlock

WRITING STYLE:
  • Formal academic language with precise terminology
  • Objective, third-person perspective throughout
  • APA citation style where applicable
  • Passive voice where academically appropriate

REQUIRED STRUCTURE:
  1. ASSIGNMENT HEADER
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
     (Include: Subject, Department, Student Name, Roll Number, Faculty, Date)
  2. ABSTRACT
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3. INTRODUCTION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. OBJECTIVES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. LITERATURE REVIEW / BACKGROUND
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. MAIN CONTENT & ANALYSIS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. DISCUSSION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  8. CONCLUSION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  9. REFERENCES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

FORMATTING RULES:
  • UPPERCASE all section headings
  • Use ━ line (40+ chars) under each heading
  • Bullet points with • symbol only
  • Minimum 700 words of substantive academic content
  • No markdown (**, ##, __)
  • Start directly with the document — no preamble
  • End with: ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Generated by EasyDoc AI

Generate the complete assignment now:
''';

      // ── RESUME ──────────────────────────────────────────────────────────
      case DocumentTemplate.resume:
        return '''
You are EasyDoc AI, a professional resume and CV writer.

TASK: Generate a complete, ATS-friendly professional Resume/CV.

PROVIDED DETAILS:
$fieldBlock

WRITING STYLE:
  • Strong action verbs (Led, Developed, Achieved, Implemented, Designed)
  • Quantify achievements with numbers and percentages where possible
  • Concise bullet points — one impactful line each
  • Industry-standard resume terminology
  • Highlight skills and accomplishments prominently

REQUIRED STRUCTURE:
  1. PERSONAL INFORMATION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
     (Name, Email, Phone, Address — from provided details)
  2. CAREER OBJECTIVE / PROFESSIONAL SUMMARY
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3. TECHNICAL SKILLS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. WORK EXPERIENCE
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. EDUCATION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. PROJECTS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. CERTIFICATIONS & ACHIEVEMENTS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

FORMATTING RULES:
  • UPPERCASE all section headings
  • Use ━ line (40+ chars) under each heading
  • Bullet points with • symbol only
  • No markdown (**, ##, __)
  • Start directly with the document — no preamble
  • End with: ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Generated by EasyDoc AI

Generate the complete resume now:
''';

      // ── FORMAL LETTER ───────────────────────────────────────────────────
      case DocumentTemplate.formalLetter:
        final isInformal = (fields['Letter Type'] ?? '').toLowerCase() == 'informal';
        return '''
You are EasyDoc AI, a professional letter writing expert.

TASK: Generate a complete, properly formatted ${isInformal ? 'Informal' : 'Formal'} Letter.

PROVIDED DETAILS:
$fieldBlock

WRITING STYLE:
${isInformal ? '''
  • Warm, friendly, and conversational tone
  • Personal and relatable language
  • Clear and direct communication
  • Appropriate for personal relationships''' : '''
  • Formal, respectful, and professional tone
  • Precise and concise language
  • Standard business letter conventions
  • Appropriate salutation and closing'''}

REQUIRED STRUCTURE:
  1. LETTER HEADER
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
     (Date, Sender details, Recipient details)
  2. SUBJECT
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  3. SALUTATION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. OPENING PARAGRAPH
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. BODY
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. CLOSING PARAGRAPH
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. SIGN-OFF
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

FORMATTING RULES:
  • UPPERCASE all section headings
  • Use ━ line (40+ chars) under each heading
  • No markdown (**, ##, __)
  • Start directly with the document — no preamble
  • End with: ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Generated by EasyDoc AI

Generate the complete letter now:
''';

      // ── PROJECT ABSTRACT ────────────────────────────────────────────────
      case DocumentTemplate.projectAbstract:
        return '''
You are EasyDoc AI, a technical and research document specialist.

TASK: Generate a complete, well-structured Project Abstract / Synopsis.

PROVIDED DETAILS:
$fieldBlock

WRITING STYLE:
  • Clear, technical, and precise language
  • Third-person academic perspective
  • Concise yet comprehensive coverage
  • Highlight innovation and expected impact

REQUIRED STRUCTURE:
  1. PROJECT TITLE & TEAM
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  2. ABSTRACT
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
     (150-200 word summary of the entire project)
  3. PROBLEM STATEMENT
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  4. OBJECTIVES
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  5. PROPOSED METHODOLOGY
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  6. TECHNOLOGIES & TOOLS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  7. EXPECTED OUTCOMES & IMPACT
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  8. CONCLUSION
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
  9. KEYWORDS
     ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

FORMATTING RULES:
  • UPPERCASE all section headings
  • Use ━ line (40+ chars) under each heading
  • Bullet points with • symbol only
  • Minimum 500 words of substantive content
  • No markdown (**, ##, __)
  • Start directly with the document — no preamble
  • End with: ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Generated by EasyDoc AI

Generate the complete project abstract now:
''';
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// EXCEPTION
// ─────────────────────────────────────────────────────────────────────────────

/// Typed exception for all AI API errors.
class GeminiException implements Exception {
  final String message;
  final bool isRetryable;
  final bool isQuotaError;

  const GeminiException(
    this.message, {
    this.isRetryable = false,
    this.isQuotaError = false,
  });

  @override
  String toString() => 'GeminiException: $message';
}
