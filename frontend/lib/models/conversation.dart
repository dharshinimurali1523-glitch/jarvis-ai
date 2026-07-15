class ConversationSummary {
  final String id;
  final String title;
  final DateTime createdAt;

  ConversationSummary({required this.id, required this.title, required this.createdAt});

  factory ConversationSummary.fromJson(Map<String, dynamic> json) {
    return ConversationSummary(
      id: json['id'] as String,
      title: (json['title'] as String?)?.trim().isNotEmpty == true ? json['title'] : 'New chat',
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
    );
  }
}
