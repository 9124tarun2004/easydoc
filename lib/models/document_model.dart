import 'package:cloud_firestore/cloud_firestore.dart';

/// Model representing a generated document in EasyDoc.
/// Includes updatedAt, wordCount stored in Firestore, and full null-safety.
class DocumentModel {
  final String id;
  final String title;
  final String topic;
  final String description;
  final String documentType;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String userId;
  final int? storedWordCount; // cached in Firestore to avoid recomputing

  const DocumentModel({
    required this.id,
    required this.title,
    required this.topic,
    required this.description,
    required this.documentType,
    required this.content,
    required this.createdAt,
    required this.userId,
    DateTime? updatedAt,
    this.storedWordCount,
  }) : updatedAt = updatedAt ?? createdAt;

  // ─── Computed Properties ──────────────────────────────────────────────────

  /// Returns a formatted date string like "May 20, 2024"
  String get formattedDate {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[createdAt.month - 1]} ${createdAt.day}, ${createdAt.year}';
  }

  /// Approximate word count — uses stored value if available
  int get wordCount {
    if (storedWordCount != null) return storedWordCount!;
    if (content.isEmpty) return 0;
    return content.trim().split(RegExp(r'\s+')).length;
  }

  // ─── Serialization ────────────────────────────────────────────────────────

  /// Convert to a Firestore-compatible map
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'topic': topic,
      'description': description,
      'documentType': documentType,
      'content': content,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'userId': userId,
      'wordCount': wordCount,
    };
  }

  /// Create a DocumentModel from a Firestore document snapshot
  factory DocumentModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final createdAt =
        (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    return DocumentModel(
      id: doc.id,
      title: (data['title'] as String?) ?? '',
      topic: (data['topic'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      documentType: (data['documentType'] as String?) ?? '',
      content: (data['content'] as String?) ?? '',
      createdAt: createdAt,
      updatedAt:
          (data['updatedAt'] as Timestamp?)?.toDate() ?? createdAt,
      userId: (data['userId'] as String?) ?? '',
      storedWordCount: (data['wordCount'] as int?),
    );
  }

  /// Create a DocumentModel from a plain map (e.g. local cache)
  factory DocumentModel.fromMap(Map<String, dynamic> data, String id) {
    final createdAt = data['createdAt'] is Timestamp
        ? (data['createdAt'] as Timestamp).toDate()
        : DateTime.tryParse(data['createdAt']?.toString() ?? '') ??
            DateTime.now();
    return DocumentModel(
      id: id,
      title: (data['title'] as String?) ?? '',
      topic: (data['topic'] as String?) ?? '',
      description: (data['description'] as String?) ?? '',
      documentType: (data['documentType'] as String?) ?? '',
      content: (data['content'] as String?) ?? '',
      createdAt: createdAt,
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : createdAt,
      userId: (data['userId'] as String?) ?? '',
      storedWordCount: data['wordCount'] as int?,
    );
  }

  /// Create a copy with updated fields
  DocumentModel copyWith({
    String? id,
    String? title,
    String? topic,
    String? description,
    String? documentType,
    String? content,
    DateTime? createdAt,
    DateTime? updatedAt,
    String? userId,
    int? storedWordCount,
  }) {
    return DocumentModel(
      id: id ?? this.id,
      title: title ?? this.title,
      topic: topic ?? this.topic,
      description: description ?? this.description,
      documentType: documentType ?? this.documentType,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      userId: userId ?? this.userId,
      storedWordCount: storedWordCount ?? this.storedWordCount,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DocumentModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}
