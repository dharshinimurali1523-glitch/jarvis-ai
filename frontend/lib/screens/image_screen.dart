import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

/// Image understanding + image generation (Section 5).
class ImageScreen extends StatefulWidget {
  const ImageScreen({super.key});

  @override
  State<ImageScreen> createState() => _ImageScreenState();
}

class _ImageScreenState extends State<ImageScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _api = ApiService();

  // Understand tab state
  File? _pickedImage;
  final _questionController = TextEditingController(text: "What's in this image?");
  String? _answer;
  bool _isAnalyzing = false;

  // Generate tab state
  final _promptController = TextEditingController();
  String? _generatedImage; // URL or base64
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked != null) setState(() => _pickedImage = File(picked.path));
  }

  Future<void> _analyze() async {
    if (_pickedImage == null) return;
    setState(() {
      _isAnalyzing = true;
      _answer = null;
    });
    try {
      final token = await _api.accessToken;
      final request = http.MultipartRequest(
        'POST',
        Uri.parse('${ApiService.baseUrl}/api/images/understand'),
      )
        ..headers['Authorization'] = 'Bearer $token'
        ..fields['question'] = _questionController.text
        ..files.add(await http.MultipartFile.fromPath('file', _pickedImage!.path));

      final streamed = await request.send();
      final body = await streamed.stream.bytesToString();
      if (streamed.statusCode != 200) throw Exception(body);

      setState(() => _answer = jsonDecode(body)['answer']);
    } catch (e) {
      setState(() => _answer = "Couldn't analyze that image right now.");
    } finally {
      setState(() => _isAnalyzing = false);
    }
  }

  Future<void> _generate() async {
    if (_promptController.text.trim().isEmpty) return;
    setState(() {
      _isGenerating = true;
      _generatedImage = null;
    });
    try {
      final token = await _api.accessToken;
      final res = await http.post(
        Uri.parse('${ApiService.baseUrl}/api/images/generate'),
        headers: {'Authorization': 'Bearer $token'},
        body: {'prompt': _promptController.text},
      );
      if (res.statusCode != 200) throw Exception(res.body);
      setState(() => _generatedImage = jsonDecode(res.body)['image']);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't generate that image right now.")),
      );
    } finally {
      setState(() => _isGenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Image AI'),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [Tab(text: 'Understand'), Tab(text: 'Generate')],
        ),
      ),
      body: Container(
        decoration: BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: TabBarView(
          controller: _tabController,
          children: [_buildUnderstandTab(), _buildGenerateTab()],
        ),
      ),
    );
  }

  Widget _buildUnderstandTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          GestureDetector(
            onTap: _pickImage,
            child: Container(
              height: 200,
              decoration: glassDecoration(),
              child: _pickedImage != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      child: Image.file(_pickedImage!, fit: BoxFit.cover, width: double.infinity),
                    )
                  : const Center(
                      child: Icon(Icons.add_photo_alternate_outlined, color: AppColors.textMutedLight, size: 40),
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _questionController,
            style: const TextStyle(color: AppColors.textLight),
            decoration: InputDecoration(
              hintText: 'Ask something about the image…',
              hintStyle: const TextStyle(color: AppColors.textMutedLight),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.sm), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton(
            onPressed: _pickedImage == null || _isAnalyzing ? null : _analyze,
            child: _isAnalyzing
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Analyze'),
          ),
          if (_answer != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: glassDecoration(),
              child: Text(_answer!, style: const TextStyle(color: AppColors.textLight)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGenerateTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          TextField(
            controller: _promptController,
            maxLines: 3,
            style: const TextStyle(color: AppColors.textLight),
            decoration: InputDecoration(
              hintText: 'Describe the image you want…',
              hintStyle: const TextStyle(color: AppColors.textMutedLight),
              filled: true,
              fillColor: Colors.white.withOpacity(0.05),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.sm), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ElevatedButton(
            onPressed: _isGenerating ? null : _generate,
            child: _isGenerating
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Generate'),
          ),
          if (_generatedImage != null) ...[
            const SizedBox(height: AppSpacing.md),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: _generatedImage!.startsWith('http')
                  ? Image.network(_generatedImage!)
                  : Image.memory(base64Decode(_generatedImage!)),
            ),
          ],
        ],
      ),
    );
  }
}
