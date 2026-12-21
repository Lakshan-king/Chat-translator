import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const ChatTranslatorApp());

class ChatTranslatorApp extends StatelessWidget {
  const ChatTranslatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Chat Translator',
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1DBF73),
          brightness: Brightness.dark,
        ),
      ),
      home: const TranslatorHomePage(),
    );
  }
}

class TranslatorHomePage extends StatefulWidget {
  const TranslatorHomePage({super.key});

  @override
  State<TranslatorHomePage> createState() => _TranslatorHomePageState();
}

class _TranslatorHomePageState extends State<TranslatorHomePage> {
  final TextEditingController _inputController = TextEditingController();
  String _apiKey = '';
  String _translatedText = '';
  bool _isLoading = false;
  bool _isClientToSinhala = true;
  String _clientLang = 'English';
  String _chatMode = 'Fiverr';

  final List<String> _languages = [
    'English',
    'Spanish',
    'German',
    'French',
    'Japanese',
    'Italian',
    'Arabic',
    'Korean',
    'Hindi'
  ];

  @override
  void initState() {
    super.initState();
    _loadApiKey();
  }

  Future<void> _loadApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => _apiKey = prefs.getString('gemini_api_key') ?? '');
  }

  Future<void> _saveApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gemini_api_key', key.trim());
    setState(() => _apiKey = key.trim());
  }

  void _showSettingsDialog() {
    final controller = TextEditingController(text: _apiKey);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gemini API Key'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'AIzaSy...',
            labelText: 'ඔයාගේ API Key එක මෙතන දාන්න',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _saveApiKey(controller.text);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('API Key එක Save වුණා!')),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _translate() async {
    if (_apiKey.isEmpty) {
      _showSettingsDialog();
      return;
    }

    final text = _inputController.text.trim();
    if (text.isEmpty) return;

    setState(() {
      _isLoading = true;
      _translatedText = '';
    });

    final tone = _chatMode == 'Fiverr'
        ? 'polite, professional $_clientLang suitable for a Fiverr freelance chat'
        : 'natural, friendly, casual $_clientLang suitable for a WhatsApp chat';

    final prompt = _isClientToSinhala
        ? 'Translate the following message into natural, easy-to-understand Sinhala. Only return the translated text:\n\n"$text"'
        : 'Translate this Sinhala or Singlish message into $tone. Only return the translated text:\n\n"$text"';

    try {
      final url = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$_apiKey',
      );
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'contents': [
            {
              'parts': [
                {'text': prompt}
              ]
            }
          ]
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final output = data['candidates'][0]['content']['parts'][0]['text'];
        setState(() => _translatedText = output.trim());
      } else {
        setState(() => _translatedText = 'Error ${response.statusCode}: API Key එක හරිද බලන්න.');
      }
    } catch (e) {
      setState(() => _translatedText = 'Connection error: Internet check කරන්න.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.trim().isNotEmpty) {
      setState(() => _inputController.text = data.text!);
      _translate();
    }
  }

  void _copyToClipboard() {
    if (_translatedText.isEmpty) return;
    Clipboard.setData(ClipboardData(text: _translatedText));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Copied! $_chatMode chat එකට paste කරන්න.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Chat Translator'),
        actions: [
          DropdownButton<String>(
            value: _clientLang,
            underline: const SizedBox(),
            items: _languages.map((lang) {
              return DropdownMenuItem(value: lang, child: Text(lang));
            }).toList(),
            onChanged: (val) => setState(() => _clientLang = val!),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: _showSettingsDialog,
            tooltip: 'API Key Settings',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('Fiverr (Pro)'),
                  selected: _chatMode == 'Fiverr',
                  onSelected: (_) => setState(() => _chatMode = 'Fiverr'),
                ),
                const SizedBox(width: 10),
                ChoiceChip(
                  label: const Text('WhatsApp (Friendly)'),
                  selected: _chatMode == 'WhatsApp',
                  onSelected: (_) => setState(() => _chatMode = 'WhatsApp'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: true, label: Text('$_clientLang → සිංහල')),
                ButtonSegment(value: false, label: Text('සිංහල → $_clientLang')),
              ],
              selected: {_isClientToSinhala},
              onSelectionChanged: (val) => setState(() => _isClientToSinhala = val.first),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _inputController,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: _isClientToSinhala
                    ? 'එයා එවපු message එක paste කරන්න...'
                    : 'සිංහලෙන් හෝ Singlish වලින් ටයිප් කරන්න...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.paste),
                  tooltip: 'Paste & Translate',
                  onPressed: _pasteFromClipboard,
                ),
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _isLoading ? null : _translate,
              icon: _isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.translate),
              label: const Text('Translate'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade900,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade800),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _isClientToSinhala
                              ? 'සිංහල තේරුම:'
                              : 'යවන්න හදපු එක ($_clientLang):',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.copy),
                          onPressed: _copyToClipboard,
                        ),
                      ],
                    ),
                    const Divider(),
                    Expanded(
                      child: SingleChildScrollView(
                        child: SelectableText(
                          _translatedText.isEmpty
                              ? 'Translation එක මෙතන පෙන්වයි...'
                              : _translatedText,
                          style: const TextStyle(fontSize: 16, height: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}  
