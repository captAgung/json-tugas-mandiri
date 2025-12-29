import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JSON + AI Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;
  late final Animation<double> _fade;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _scale = Tween<double>(begin: 0.8, end: 1.0).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _ctrl.forward();
    // After a short delay navigate to main screen
    Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const JsonAiDemo()));
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: Theme.of(context).colorScheme.primary.withAlpha(13),
        child: Center(
          child: FadeTransition(
            opacity: _fade,
            child: ScaleTransition(
              scale: _scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Colors.black.withAlpha(20), blurRadius: 12, offset: const Offset(0, 6))],
                    ),
                    child: const Icon(Icons.code, size: 48, color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  Text('JSON + AI', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Analyze and improve your JSON', style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class JsonAiDemo extends StatefulWidget {
  const JsonAiDemo({super.key});

  @override
  State<JsonAiDemo> createState() => _JsonAiDemoState();
}

class _JsonAiDemoState extends State<JsonAiDemo> {
  Map<String, dynamic> _profile = {
    'name': 'Budi',
    'age': 25,
    'email': 'budi@example.com',
    'skills': ['Dart', 'Flutter']
  };

  final TextEditingController _jsonController = TextEditingController();
  final TextEditingController _apiKeyController = TextEditingController();
  String _aiResult = '';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _jsonController.text = const JsonEncoder.withIndent('  ').convert(_profile);
  }

  @override
  void dispose() {
    _jsonController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  void _encodeJsonToState() {
    try {
      final decoded = jsonDecode(_jsonController.text);
      if (decoded is Map<String, dynamic>) {
        setState(() {
          _profile = decoded;
          _aiResult = 'JSON parsed and stored in memory.';
        });
      } else {
        setState(() {
          _aiResult = 'JSON is not an object (expected top-level Map).';
        });
      }
    } catch (e) {
      setState(() {
        _aiResult = 'Error parsing JSON: $e';
      });
    }
  }

  Future<void> _callOpenAI(String apiKey, String jsonText) async {
    setState(() {
      _loading = true;
      _aiResult = '';
    });
    try {
      final url = Uri.parse('https://api.openai.com/v1/chat/completions');
      final body = {
        'model': 'gpt-4o-mini',
        'messages': [
          {
            'role': 'system',
            'content':
                'You are a helpful assistant that critiques JSON structure and suggests improvements.'
          },
          {
            'role': 'user',
            'content': 'Please review this JSON and give a concise critique and suggested improved JSON:\n$jsonText'
          }
        ],
        'max_tokens': 600
      };

      final res = await http.post(url,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey'
          },
          body: jsonEncode(body));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body);
        final content = decoded['choices']?[0]?['message']?['content'];
        setState(() {
          _aiResult = content?.toString() ?? 'No content in AI response.';
        });
      } else {
        setState(() {
          _aiResult = 'OpenAI request failed: ${res.statusCode} ${res.reasonPhrase}';
        });
      }
    } catch (e) {
      setState(() {
        _aiResult = 'Error calling OpenAI: $e';
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  String _localAnalyzeJson(String jsonText) {
    try {
      final data = jsonDecode(jsonText);
      final buffer = StringBuffer();
      if (data is Map<String, dynamic>) {
        buffer.writeln('Top-level object with ${data.length} keys.');
        if (!data.containsKey('id')) buffer.writeln('- Suggestion: add an `id` field.');
        if (!data.containsKey('created_at')) buffer.writeln('- Suggestion: add `created_at` timestamp.');
        if (data['email'] != null && data['email'] is String && !data['email'].toString().contains('@')) {
          buffer.writeln('- Warning: `email` value does not look valid.');
        }
      } else if (data is List) {
        buffer.writeln('Top-level array with ${data.length} items.');
        buffer.writeln('- Suggestion: wrap items in an object with a metadata field.');
      } else {
        buffer.writeln('JSON top-level is a ${data.runtimeType}.');
      }
      return buffer.toString();
    } catch (e) {
      return 'Local analysis failed: $e';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('JSON + AI Demo')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      elevation: 4,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.data_object_outlined, size: 20),
                                const SizedBox(width: 8),
                                Text('JSON Editor', style: Theme.of(context).textTheme.titleMedium),
                                const Spacer(),
                                IconButton(
                                  onPressed: () {
                                    setState(() {
                                      _jsonController.text = const JsonEncoder.withIndent('  ').convert(_profile);
                                    });
                                  },
                                  icon: const Icon(Icons.refresh),
                                  tooltip: 'Reset to example',
                                )
                              ],
                            ),
                            const SizedBox(height: 8),
                            SizedBox(
                              height: 180,
                              child: TextField(
                                controller: _jsonController,
                                maxLines: null,
                                expands: false,
                                decoration: const InputDecoration(border: OutlineInputBorder()),
                                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [const Icon(Icons.vpn_key), const SizedBox(width: 8), Text('OpenAI (optional)', style: Theme.of(context).textTheme.titleMedium)]),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _apiKeyController,
                              obscureText: true,
                              decoration: const InputDecoration(hintText: 'Paste API key here (will not be saved)', border: OutlineInputBorder()),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: _encodeJsonToState,
                                    icon: const Icon(Icons.save),
                                    label: const Text('Save JSON'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: _loading
                                        ? null
                                        : () async {
                                            final key = _apiKeyController.text.trim();
                                            if (key.isEmpty) {
                                              setState(() {
                                                _aiResult = _localAnalyzeJson(_jsonController.text);
                                              });
                                            } else {
                                              await _callOpenAI(key, _jsonController.text);
                                            }
                                          },
                                    icon: const Icon(Icons.smart_toy),
                                    label: _loading ? const Text('Analyzing...') : const Text('Analyze with AI'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: Card(
                        elevation: 2,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        child: Padding(
                          padding: const EdgeInsets.all(12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [const Icon(Icons.analytics), const SizedBox(width: 8), Text('Analysis', style: Theme.of(context).textTheme.titleMedium)]),
                              const SizedBox(height: 8),
                              Expanded(
                                child: SingleChildScrollView(
                                  child: AnimatedSize(
                                    duration: const Duration(milliseconds: 300),
                                    child: Text(_aiResult.isEmpty ? 'No analysis yet.' : _aiResult),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
      // loading overlay
      floatingActionButton: _loading
          ? Container(
              width: double.infinity,
              height: double.infinity,
              color: Colors.black.withAlpha(77),
              child: const Center(child: CircularProgressIndicator()),
            )
          : null,
    );
  }
}
