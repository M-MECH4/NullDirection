import 'package:cloud_firestore/cloud_firestore.dart';

class NewsItem {
  const NewsItem({
    required this.id,
    required this.title,
    required this.summary,
    required this.category,
    required this.severity,
    required this.publishedBy,
    required this.publishedAt,
  });

  final String id;
  final String title;
  final String summary;
  final String category;
  final String severity;
  final String publishedBy;
  final DateTime publishedAt;

  factory NewsItem.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data() ?? {};
    final rawTime = data['publishedAt'] ?? data['published_at'];
    DateTime parsedTime = DateTime.now();
    if (rawTime is Timestamp) {
      parsedTime = rawTime.toDate().toLocal();
    } else if (rawTime is String) {
      parsedTime = DateTime.tryParse(rawTime)?.toLocal() ?? DateTime.now();
    }

    return NewsItem(
      id: doc.id,
      title: (data['title'] ?? '').toString(),
      summary: (data['summary'] ?? '').toString(),
      category: (data['category'] ?? 'Advisory').toString(),
      severity: (data['severity'] ?? 'info').toString(),
      publishedBy:
          (data['publishedBy'] ?? data['published_by'] ?? 'Admin').toString(),
      publishedAt: parsedTime,
    );
  }
}
