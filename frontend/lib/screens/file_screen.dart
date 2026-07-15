import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:file_picker/file_picker.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

/// File analysis: PDF reader, summarization, translation, grammar
/// correction (Section 5).
class FileScreen extends StatefulWidget {
  const FileScreen({super.key});

  @override
  State<FileScreen> createState() => _FileScreenState();
}

class _FileScreenState extends State<FileScreen> {
  final _api = ApiService();
  PlatformFile? _pickedFile;
  String _task = 'summarize';
  String? _result;
  bool _isProcessing = false;

  final _tasks = const {
    'summarize': 'Summarize',
    'key_points': 'Key points',
    'grammar': 'Fix grammar',
    'translate_ta': 'Translate → Tamil',
    'translate_hi': 'Translate → Hindi',
    'translate_ml': 'Translate → Malayalam',
    'translate_en': 'Translate → English',
  };

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'txt', 'md', 'csv'],
    );
    if (result != null && result.files.isNotEmpty) {
      setState(() => _pickedFile = result.files.first);
    }
  }

  Future<void> _analyze() async {
    if (_pickedFile?.path == null) return;
    setState(() {
      _isProcessing = true;
      _result = null;
    });
    try {
      final token = await _api.accessToken;
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiService.baseUrl}/api/files/analyze'),
      )
        ..headers['Authorization'] = 'Bearer $token'
        ..fields['task'] = _task
        ..files.add(await http.MultipartFile.fromPath('file', _pickedFile!.path!));

      final streamed = await request.send();
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode != 200) throw Exception(body);

      setState(() => _result = jsonDecode(body)['result']);
    } catch (e) {
      setState(() => _result = "Couldn't process that file right now.");
    } finally {
      setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('File AI')),
      body: Container(
        decoration: BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                onTap: _pickFile,
                child: Container(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  decoration: glassDecoration(),
                  child: Row(
                    children: [
                      const Icon(Icons.upload_file_outlined, color: AppColors.accent),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _pickedFile?.name ?? 'Tap to choose a PDF, TXT, MD, or CSV file',
                          style: const TextStyle(color: AppColors.textLight),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _tasks.entries.map((e) {
                  final selected = _task == e.key;
                  return ChoiceChip(
                    label: Text(e.value),
                    selected: selected,
                    onSelected: (_) => setState(() => _task = e.key),
                    selectedColor: AppColors.accent,
                    backgroundColor: Colors.white.withOpacity(0.08),
                    labelStyle: TextStyle(color: selected ? Colors.white : AppColors.textMutedLight),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              ElevatedButton(
                onPressed: _pickedFile == null || _isProcessing ? null : _analyze,
                child: _isProcessing
                    ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Text('Run'),
              ),
              if (_result != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: glassDecoration(),
                  child: Text(_result!, style: const TextStyle(color: AppColors.textLight)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
