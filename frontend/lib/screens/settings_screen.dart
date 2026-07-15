import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'login_screen.dart';
import 'memory_screen.dart';

/// Settings & Customization (Section 19). Options here map directly to
/// PATCH /api/settings on the backend.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _theme = 'system';
  String _language = 'en';
  String _voice = 'deep_male';

  final _languages = const {
    'en': 'English',
    'ta': 'Tamil',
    'hi': 'Hindi',
    'ml': 'Malayalam',
    'tanglish': 'Tanglish',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Container(
        decoration: BoxDecoration(gradient: AppTheme.backgroundGradient),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            _sectionCard(
              title: 'Appearance',
              children: [
                _radioRow('Theme', _theme, const {
                  'system': 'System',
                  'dark': 'Dark',
                  'light': 'Light',
                }, (v) => setState(() => _theme = v)),
              ],
            ),
            _sectionCard(
              title: 'Language (Section 14)',
              children: [
                _radioRow('Language', _language, _languages, (v) => setState(() => _language = v)),
              ],
            ),
            _sectionCard(
              title: 'Voice',
              children: [
                _radioRow('AI Voice', _voice, const {
                  'deep_male': 'Deep Male (default)',
                  'warm_female': 'Warm Female',
                }, (v) => setState(() => _voice = v)),
              ],
            ),
            _sectionCard(
              title: 'Memory & Privacy',
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('View / delete memories', style: TextStyle(color: AppColors.textLight)),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.textMutedLight),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MemoryScreen()),
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Export chat history', style: TextStyle(color: AppColors.textLight)),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.textMutedLight),
                  onTap: () {},
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            OutlinedButton(
              onPressed: () async {
                await ApiService().logout();
                if (!context.mounted) return;
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              },
              child: const Text('Log out'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({required String title, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: glassDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  color: AppColors.textMutedLight, fontSize: 13, fontWeight: FontWeight.w600)),
          const SizedBox(height: AppSpacing.sm),
          ...children,
        ],
      ),
    );
  }

  Widget _radioRow(
    String label,
    String groupValue,
    Map<String, String> options,
    ValueChanged<String> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: options.entries.map((e) {
        return RadioListTile<String>(
          contentPadding: EdgeInsets.zero,
          activeColor: AppColors.accent,
          title: Text(e.value, style: const TextStyle(color: AppColors.textLight)),
          value: e.key,
          groupValue: groupValue,
          onChanged: (v) => onChanged(v!),
        );
      }).toList(),
    );
  }
}
