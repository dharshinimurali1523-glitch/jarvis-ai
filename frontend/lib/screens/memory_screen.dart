import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class MemoryItem {
  final String id;
  final String fact;
  MemoryItem({required this.id, required this.fact});

  factory MemoryItem.fromJson(Map<String, dynamic> json) =>
      MemoryItem(id: json['id'], fact: json['fact']);
}

/// Lets the user view and delete everything JARVIS remembers about them
/// (Section 18 — full transparency and control over long-term memory).
class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  final _api = ApiService();
  late Future<List<MemoryItem>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<MemoryItem>> _load() async {
    final token = await _api.accessToken;
    final res = await http.get(
      Uri.parse('${ApiService.baseUrl}/api/memories'),
      headers: {'Authorization': 'Bearer $token'},
    );
    if (res.statusCode != 200) throw Exception('Could not load memories');
    return (jsonDecode(res.body) as List).map((e) => MemoryItem.fromJson(e)).toList();
  }

  Future<void> _delete(String id) async {
    final token = await _api.accessToken;
    await http.delete(
      Uri.parse('${ApiService.baseUrl}/api/memories/$id'),
      headers: {'Authorization': 'Bearer $token'},
    );
    setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('What JARVIS remembers')),
      body: Container(
        decoration: BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: FutureBuilder<List<MemoryItem>>(
          future: _future,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator(color: AppColors.accent));
            }
            final memories = snapshot.data!;
            if (memories.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Text(
                    "JARVIS hasn't saved anything about you yet.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textMutedLight),
                  ),
                ),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(AppSpacing.md),
              itemCount: memories.length,
              itemBuilder: (context, i) {
                final m = memories[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: glassDecoration(radius: AppRadius.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(m.fact, style: const TextStyle(color: AppColors.textLight)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        onPressed: () => _delete(m.id),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// Consent dialog: "Should I remember this?" (Section 18 — never save
/// silently). Call this from chat_screen when the backend flags a candidate
/// via the X-Memory-Candidate response header.
Future<void> showMemoryConsentDialog(BuildContext context, String candidateFact) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.midBlue,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.lg)),
      title: const Text('Remember this?', style: TextStyle(color: AppColors.textLight)),
      content: Text('"$candidateFact"', style: const TextStyle(color: AppColors.textMutedLight)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
        ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes, remember')),
      ],
    ),
  );

  if (confirmed == true) {
    final api = ApiService();
    final token = await api.accessToken;
    await http.post(
      Uri.parse('${ApiService.baseUrl}/api/memories'),
      headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
      body: jsonEncode({'fact': candidateFact}),
    );
  }
}
