import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:excel/excel.dart' as excel_lib;
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Immersive system UI
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
  ));
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  runApp(const ToxicLensApp());
}

class ToxicLensApp extends StatefulWidget {
  const ToxicLensApp({super.key});

  @override
  State<ToxicLensApp> createState() => _ToxicLensAppState();
}

class _ToxicLensAppState extends State<ToxicLensApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ToxicLens',
      themeMode: _themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE53935),
          brightness: Brightness.light,
          surface: const Color(0xFFF8F9FA),
        ),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w900,
            color: Color(0xFF1A1C1E),
            letterSpacing: -0.5,
          ),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: const Color(0xFFE1E2E5).withValues(alpha: 0.5)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey.withValues(alpha: 0.2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE53935), width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE53935),
          brightness: Brightness.dark,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
          ),
        ),
      ),
      home: AnnotationScreen(toggleTheme: _toggleTheme, themeMode: _themeMode),
    );
  }
}

class Comment {
  final String id;
  final String text;
  final String langType;
  String? severity;
  String? hateType;
  String? target;
  bool isImplicit;
  bool isSarcasm;
  bool isAnnotated;
  bool isSkipped;
  DateTime? annotatedAt;

  Comment({
    required this.id,
    required this.text,
    required this.langType,
    this.severity,
    this.hateType,
    this.target,
    this.isImplicit = false,
    this.isSarcasm = false,
    this.isAnnotated = false,
    this.isSkipped = false,
    this.annotatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'text': text,
      'langType': langType,
      'severity': severity,
      'hateType': hateType,
      'target': target,
      'isImplicit': isImplicit,
      'isSarcasm': isSarcasm,
      'isAnnotated': isAnnotated,
      'isSkipped': isSkipped,
      'annotatedAt': annotatedAt?.toIso8601String(),
    };
  }

  factory Comment.fromMap(Map<String, dynamic> map) {
    return Comment(
      id: map['id'],
      text: map['text'],
      langType: map['langType'],
      severity: map['severity'],
      hateType: map['hateType'],
      target: map['target'],
      isImplicit: map['isImplicit'] ?? false,
      isSarcasm: map['isSarcasm'] ?? false,
      isAnnotated: map['isAnnotated'] ?? false,
      isSkipped: map['isSkipped'] ?? false,
      annotatedAt: map['annotatedAt'] != null ? DateTime.parse(map['annotatedAt']) : null,
    );
  }

  factory Comment.fromList(List<dynamic> row) {
    String id = row[0].toString();
    String text = row.length > 4 ? row[4].toString() : (row.length > 1 ? row[1].toString() : '');
    String lang = row.length > 5 ? row[5].toString() : 'unknown';
    
    Comment comment = Comment(id: id, text: text, langType: lang);
    
    final validSeverities = ['None', 'Low', 'Medium', 'High'];
    final validHateTypes = ['None', 'Insult', 'Harassment', 'Religious', 'Gender-based', 'Others'];

    if (row.length > 6 && row[6] != null) {
      String sev = row[6].toString().trim();
      if (validSeverities.contains(sev)) {
        comment.severity = sev;
        comment.isAnnotated = true;
      }
    }
    if (row.length > 7 && row[7] != null) {
      String ht = row[7].toString().trim();
      if (validHateTypes.contains(ht)) {
        comment.hateType = ht;
      }
    }
    if (row.length > 8) comment.target = row[8]?.toString();
    if (row.length > 9) comment.isImplicit = row[9].toString() == '1' || row[9].toString().toLowerCase() == 'true';
    if (row.length > 10) comment.isSarcasm = row[10].toString() == '1' || row[10].toString().toLowerCase() == 'true';
    
    return comment;
  }
}

class AnnotationScreen extends StatefulWidget {
  final VoidCallback toggleTheme;
  final ThemeMode themeMode;

  const AnnotationScreen({super.key, required this.toggleTheme, required this.themeMode});

  @override
  State<AnnotationScreen> createState() => _AnnotationScreenState();
}

class _AnnotationScreenState extends State<AnnotationScreen> {
  List<Comment> _comments = [];
  int _currentIndex = 0;
  final TextEditingController _targetController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadPersistedData();
  }

  Future<void> _loadPersistedData() async {
    setState(() => _isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    final String? commentsJson = prefs.getString('annotated_comments');
    if (commentsJson != null) {
      final List<dynamic> decoded = jsonDecode(commentsJson);
      setState(() {
        _comments = decoded.map((m) => Comment.fromMap(m)).toList();
        _currentIndex = prefs.getInt('current_index') ?? 0;
      });
      _loadCurrentCommentData();
    }
    setState(() => _isLoading = false);
  }

  Future<void> _persistData() async {
    if (_comments.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(_comments.map((c) => c.toMap()).toList());
    await prefs.setString('annotated_comments', encoded);
    await prefs.setInt('current_index', _currentIndex);
  }

  void _loadCurrentCommentData() {
    if (_comments.isNotEmpty && _currentIndex < _comments.length) {
      _targetController.text = _comments[_currentIndex].target ?? '';
    }
  }

  void _loadSampleData() {
    HapticFeedback.mediumImpact();
    setState(() {
      _comments = [
        Comment(id: 'SAMP_001', text: 'এরক মেয়েদের জন্য ছেলেদের মাথা নষ্ট হয়ে যায়', langType: 'bn'),
        Comment(id: 'SAMP_002', text: 'Fazil meye and chutia cele', langType: 'romanized'),
        Comment(id: 'SAMP_003', text: 'মিথ্যা কথা ওর বাপ রে মানুষ বলে শাহরিয়ার কবির মুরগি চোরা।', langType: 'bn'),
        Comment(id: 'SAMP_004', text: 'Ei shoitan may ta holo nastik', langType: 'romanized'),
        Comment(id: 'SAMP_005', text: 'You are a complete idiot for saying that.', langType: 'en'),
      ];
      _currentIndex = 0;
    });
    _loadCurrentCommentData();
    _persistData();
    _showSuccess('Sample dataset loaded.');
  }

  String _formatGoogleSheetUrl(String url) {
    if (url.contains('/edit')) {
      return url.replaceFirst(RegExp(r'/edit.*'), '/export?format=csv');
    }
    return url;
  }

  Future<void> _loadFromGoogleSheet() async {
    TextEditingController urlController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sync Google Sheet'),
        content: TextField(
          controller: urlController,
          decoration: const InputDecoration(
            hintText: 'Paste Google Sheet link here',
            labelText: 'Cloud URL',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              HapticFeedback.lightImpact();
              String url = _formatGoogleSheetUrl(urlController.text.trim());
              if (url.isNotEmpty) {
                Navigator.pop(context);
                setState(() => _isLoading = true);
                try {
                  var response = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 15));
                  if (response.statusCode == 200) {
                    String decodedBody = utf8.decode(response.bodyBytes);
                    List<List<dynamic>> csvTable = const CsvToListConverter().convert(decodedBody);
                    List<Comment> loadedComments = [];
                    for (int i = 1; i < csvTable.length; i++) {
                      if (csvTable[i].isNotEmpty) {
                        loadedComments.add(Comment.fromList(csvTable[i]));
                      }
                    }
                    if (loadedComments.isNotEmpty) {
                      setState(() {
                        _comments = loadedComments;
                        _currentIndex = 0;
                      });
                      _loadCurrentCommentData();
                      _persistData();
                      _showSuccess('Sync complete.');
                    }
                  }
                } catch (e) {
                  _showError('Sync failed.');
                } finally {
                  setState(() => _isLoading = false);
                }
              }
            },
            child: const Text('Import'),
          ),
        ],
      ),
    );
  }

  Future<void> _loadFromExcel() async {
    setState(() => _isLoading = true);
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result != null) {
        HapticFeedback.lightImpact();
        var bytes = File(result.files.single.path!).readAsBytesSync();
        var excel = excel_lib.Excel.decodeBytes(bytes);

        List<Comment> loadedComments = [];
        for (var table in excel.tables.keys) {
          var rows = excel.tables[table]!.rows;
          for (int i = 1; i < rows.length; i++) {
            var row = rows[i];
            if (row.isNotEmpty) {
              List<dynamic> dynamicRow = row.map((cell) => cell?.value).toList();
              loadedComments.add(Comment.fromList(dynamicRow));
            }
          }
        }

        if (loadedComments.isNotEmpty) {
          setState(() {
            _comments = loadedComments;
            _currentIndex = 0;
          });
          _loadCurrentCommentData();
          _persistData();
          _showSuccess('Import successful.');
        }
      }
    } catch (e) {
      _showError('Import failed.');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showError(String message) {
    HapticFeedback.vibrate();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: const Color(0xFF2E7D32),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _saveAndNext() {
    if (_comments[_currentIndex].severity == null) {
      _showError('Please select a severity level.');
      return;
    }

    HapticFeedback.mediumImpact();
    setState(() {
      _comments[_currentIndex].isAnnotated = true;
      _comments[_currentIndex].isSkipped = false;
      _comments[_currentIndex].annotatedAt = DateTime.now();
    });

    if (_currentIndex < _comments.length - 1) {
      setState(() {
        _currentIndex++;
        _loadCurrentCommentData();
      });
      _persistData();
    } else {
      _persistData();
      _showCompletionDialog();
    }
  }

  void _skipComment() {
    HapticFeedback.selectionClick();
    setState(() {
      _comments[_currentIndex].isSkipped = true;
      _comments[_currentIndex].isAnnotated = false;
      _comments[_currentIndex].annotatedAt = DateTime.now();
    });

    if (_currentIndex < _comments.length - 1) {
      setState(() {
        _currentIndex++;
        _loadCurrentCommentData();
      });
      _persistData();
    } else {
      _persistData();
      _showCompletionDialog();
    }
  }

  void _previousComment() {
    if (_currentIndex > 0) {
      HapticFeedback.selectionClick();
      setState(() {
        _currentIndex--;
        _loadCurrentCommentData();
      });
      _persistData();
    }
  }

  void _showCompletionDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.check_circle_rounded, size: 64, color: Color(0xFF2E7D32)),
        title: const Text('Batch Complete'),
        content: const Text('You processed all comments. Ready to export your findings?'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (context) => HistoryScreen(comments: _comments)));
            },
            child: const Text('Review History'),
          ),
          FilledButton.icon(
            onPressed: () async {
              HapticFeedback.selectionClick();
              Navigator.pop(context);
              await exportToCsv(context, _comments);
            },
            icon: const Icon(Icons.file_download_outlined),
            label: const Text('Export Data'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    bool isLight = Theme.of(context).brightness == Brightness.light;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: isLight ? Brightness.dark : Brightness.light,
      ),
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.lens_blur_rounded, color: Theme.of(context).colorScheme.primary, size: 24),
              ),
              const SizedBox(width: 12),
              const Text('ToxicLens'),
            ],
          ),
          actions: [
            if (_comments.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_currentIndex + 1}/${_comments.length}',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: Theme.of(context).colorScheme.primary),
                ),
              ),
              const SizedBox(width: 8),
            ],
            IconButton(
              icon: Icon(widget.themeMode == ThemeMode.light ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
              onPressed: () {
                HapticFeedback.selectionClick();
                widget.toggleTheme();
              },
            ),
            const SizedBox(width: 8),
          ],
        ),
        drawer: _buildDrawer(),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: _comments.isEmpty
                    ? _buildEmptyState()
                    : Column(
                        children: [
                          LinearProgressIndicator(
                            value: (_currentIndex + 1) / _comments.length,
                            minHeight: 4,
                            backgroundColor: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.2),
                          ),
                          Expanded(
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 400),
                                    transitionBuilder: (Widget child, Animation<double> animation) {
                                      return FadeTransition(opacity: animation, child: SlideTransition(
                                        position: Tween<Offset>(begin: const Offset(0.02, 0), end: Offset.zero).animate(animation),
                                        child: child,
                                      ));
                                    },
                                    child: _buildCommentCard(_comments[_currentIndex], key: ValueKey(_currentIndex)),
                                  ),
                                  const SizedBox(height: 24),
                                  _buildSection(
                                    icon: Icons.warning_amber_rounded,
                                    title: 'Severity Level',
                                    child: _buildSeverityChips(_comments[_currentIndex]),
                                  ),
                                  const SizedBox(height: 24),
                                  _buildSection(
                                    icon: Icons.category_outlined,
                                    title: 'Hate Category',
                                    child: _buildHateTypeDropdown(_comments[_currentIndex]),
                                  ),
                                  const SizedBox(height: 24),
                                  _buildSection(
                                    icon: Icons.person_pin_outlined,
                                    title: 'Target Entity',
                                    child: TextField(
                                      controller: _targetController,
                                      style: const TextStyle(fontSize: 16),
                                      decoration: const InputDecoration(
                                        hintText: 'Identify target group...',
                                        prefixIcon: Icon(Icons.search_rounded, size: 22),
                                      ),
                                      onChanged: (value) {
                                        _comments[_currentIndex].target = value;
                                        _persistData();
                                      },
                                    ),
                                  ),
                                  const SizedBox(height: 24),
                                  _buildSection(
                                    icon: Icons.flag_outlined,
                                    title: 'Contextual Flags',
                                    child: _buildToggleSection(_comments[_currentIndex]),
                                  ),
                                  const SizedBox(height: 48),
                                  _buildNavigationButtons(),
                                  const SizedBox(height: 24),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
      ),
    );
  }

  Widget _buildSection({required IconData icon, required String title, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                title.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.0,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
        child,
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.auto_stories_rounded, size: 80, color: Theme.of(context).colorScheme.primary),
            ),
            const SizedBox(height: 32),
            Text('NLP Annotation Suite', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 12),
            const Text(
              'Load your dataset from the menu to start labeling and analyzing content.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey, fontSize: 16, height: 1.5),
            ),
            const SizedBox(height: 48),
            FilledButton.icon(
              onPressed: () {
                HapticFeedback.lightImpact();
                Scaffold.of(context).openDrawer();
              },
              icon: const Icon(Icons.menu_open_rounded),
              label: const Text('Open Project Menu'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 60),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary),
            margin: EdgeInsets.zero,
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.security_rounded, color: Colors.white, size: 48),
                  SizedBox(height: 12),
                  Text('ToxicLens Pro', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                  Text('Advanced Dataset Platform', style: TextStyle(color: Colors.white70, fontSize: 12)),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                _drawerLabel('IMPORT DATA'),
                _buildDrawerTile(Icons.play_arrow_rounded, 'Load Sample Data', () {
                  Navigator.pop(context);
                  _loadSampleData();
                }),
                _buildDrawerTile(Icons.table_view_rounded, 'Import Excel File', () {
                  Navigator.pop(context);
                  _loadFromExcel();
                }),
                _buildDrawerTile(Icons.cloud_sync_rounded, 'Sync Google Sheet', () {
                  Navigator.pop(context);
                  _loadFromGoogleSheet();
                }),
                const Divider(height: 40),
                _drawerLabel('SESSION'),
                _buildDrawerTile(Icons.history_rounded, 'Review History', () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (context) => HistoryScreen(comments: _comments)));
                }),
                _buildDrawerTile(Icons.analytics_rounded, 'Statistics', () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(builder: (context) => DashboardScreen(comments: _comments)));
                }),
                _buildDrawerTile(Icons.file_download_outlined, 'Download CSV', () async {
                  HapticFeedback.selectionClick();
                  Navigator.pop(context);
                  await exportToCsv(context, _comments);
                }),
              ],
            ),
          ),
          const Divider(),
          _buildDrawerTile(Icons.delete_forever_rounded, 'Reset Workspace', () async {
            bool confirm = await showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Reset All Data?'),
                content: const Text('This action will delete all progress permanently.'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                  TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
                ],
              ),
            ) ?? false;
            if (confirm) {
              HapticFeedback.heavyImpact();
              if (mounted) Navigator.pop(context);
              final prefs = await SharedPreferences.getInstance();
              await prefs.clear();
              setState(() { _comments = []; _currentIndex = 0; });
            }
          }),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _drawerLabel(String text) => Padding(
    padding: const EdgeInsets.only(left: 16, bottom: 8, top: 8),
    child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey, letterSpacing: 1.2)),
  );

  Widget _buildDrawerTile(IconData icon, String title, VoidCallback onTap) {
    return ListTile(
      leading: Icon(icon, size: 24, color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.8)),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
      onTap: onTap,
      dense: true,
    );
  }

  Widget _buildCommentCard(Comment comment, {Key? key}) {
    return Card(
      key: key,
      child: Container(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(comment.id, style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary, fontSize: 12)),
                ),
                const SizedBox(width: 10),
                Text(comment.langType.toUpperCase(), style: const TextStyle(color: Colors.grey, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 1)),
                const Spacer(),
                if (comment.isAnnotated)
                  const Icon(Icons.verified_rounded, color: Color(0xFF2E7D32), size: 22),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              comment.text,
              style: const TextStyle(fontSize: 22, height: 1.5, fontWeight: FontWeight.w600, color: Color(0xFF1A1C1E)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSeverityChips(Comment comment) {
    final options = ['None', 'Low', 'Medium', 'High'];
    return SegmentedButton<String>(
      showSelectedIcon: false,
      segments: options.map((s) => ButtonSegment(
        value: s, 
        label: Text(s, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))
      )).toList(),
      selected: {comment.severity ?? 'None'},
      onSelectionChanged: (newSelection) {
        HapticFeedback.selectionClick();
        setState(() => comment.severity = newSelection.first);
        _persistData();
      },
    );
  }

  Widget _buildHateTypeDropdown(Comment comment) {
    final categories = ['None', 'Insult', 'Harassment', 'Religious', 'Gender-based', 'Others'];
    String? currentVal = categories.contains(comment.hateType) ? comment.hateType : null;
    return DropdownButtonFormField<String>(
      key: ValueKey('dropdown_${comment.id}'),
      style: const TextStyle(fontSize: 16, color: Color(0xFF1A1C1E)),
      decoration: const InputDecoration(
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      value: currentVal,
      hint: const Text('Select hate type'),
      items: categories.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontWeight: FontWeight.w500)))).toList(),
      onChanged: (v) {
        HapticFeedback.selectionClick();
        setState(() => comment.hateType = v);
        _persistData();
      },
    );
  }

  Widget _buildToggleSection(Comment comment) {
    return Row(
      children: [
        _buildCustomChip('Implicit', comment.isImplicit, (v) {
          HapticFeedback.selectionClick();
          setState(() => comment.isImplicit = v);
          _persistData();
        }),
        const SizedBox(width: 12),
        _buildCustomChip('Sarcasm', comment.isSarcasm, (v) {
          HapticFeedback.selectionClick();
          setState(() => comment.isSarcasm = v);
          _persistData();
        }),
      ],
    );
  }

  Widget _buildCustomChip(String label, bool value, Function(bool) onChanged) {
    return Expanded(
      child: FilterChip(
        label: Center(child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold))),
        selected: value,
        onSelected: onChanged,
        padding: const EdgeInsets.symmetric(vertical: 16),
        showCheckmark: false,
        selectedColor: Theme.of(context).colorScheme.primaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildNavigationButtons() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              flex: 1,
              child: OutlinedButton(
                onPressed: _previousComment,
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 4,
              child: FilledButton.icon(
                onPressed: _saveAndNext,
                icon: Icon(_currentIndex == _comments.length - 1 ? Icons.verified_rounded : Icons.arrow_forward_rounded, size: 20),
                label: Text(
                  _currentIndex == _comments.length - 1 ? 'FINISH SESSION' : 'SAVE & NEXT',
                  style: const TextStyle(fontWeight: FontWeight.w900, letterSpacing: 0.5),
                ),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: _skipComment,
          icon: const Icon(Icons.skip_next_rounded, size: 18),
          label: const Text('Skip for now', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          style: TextButton.styleFrom(foregroundColor: Colors.grey.shade600),
        ),
      ],
    );
  }
}

class HistoryScreen extends StatelessWidget {
  final List<Comment> comments;
  const HistoryScreen({super.key, required this.comments});

  @override
  Widget build(BuildContext context) {
    final processed = comments.where((c) => c.isAnnotated || c.isSkipped).toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Session History'),
        actions: [
          if (processed.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.file_download_outlined),
              onPressed: () => exportToCsv(context, comments),
            ),
        ],
      ),
      body: processed.isEmpty
          ? const Center(child: Text('No history found.'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: processed.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final c = processed[index];
                return Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    leading: CircleAvatar(
                      backgroundColor: c.isSkipped ? Colors.amber.withValues(alpha: 0.1) : const Color(0xFF2E7D32).withValues(alpha: 0.1),
                      child: Icon(c.isSkipped ? Icons.redo_rounded : Icons.check_rounded, color: c.isSkipped ? Colors.amber : const Color(0xFF2E7D32), size: 20),
                    ),
                    title: Text(c.text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(c.isSkipped ? 'Skipped' : '${c.severity} • ${c.hateType}', style: const TextStyle(fontSize: 12)),
                    onTap: () => _showDetail(context, c),
                  ),
                );
              },
            ),
    );
  }

  void _showDetail(BuildContext context, Comment c) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 12, 32, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 24), decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
            Text('Details', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            _detailItem('ID', c.id),
            _detailItem('TEXT', c.text),
            _detailItem('LANGUAGE', c.langType.toUpperCase()),
            const Divider(height: 40),
            Row(
              children: [
                Expanded(child: _detailItem('SEVERITY', c.severity ?? 'N/A')),
                Expanded(child: _detailItem('HATE TYPE', c.hateType ?? 'N/A')),
              ],
            ),
            _detailItem('TARGET', c.target ?? 'None'),
            Row(
              children: [
                Expanded(child: _detailItem('IMPLICIT', c.isImplicit ? '1' : '0')),
                Expanded(child: _detailItem('SARCASM', c.isSarcasm ? '1' : '0')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey, letterSpacing: 1.2)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class DashboardScreen extends StatelessWidget {
  final List<Comment> comments;
  const DashboardScreen({super.key, required this.comments});

  @override
  Widget build(BuildContext context) {
    final annotated = comments.where((c) => c.isAnnotated).length;
    final skipped = comments.where((c) => c.isSkipped).length;
    final total = comments.length;
    final progress = total > 0 ? (annotated + skipped) / total : 0.0;

    return Scaffold(
      appBar: AppBar(title: const Text('Performance')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Card(
              color: Theme.of(context).colorScheme.primary,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Total Progress', style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          Text('${(progress * 100).toStringAsFixed(1)}%', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
                        ],
                      ),
                    ),
                    CircularProgressIndicator(value: progress, color: Colors.white, strokeWidth: 8, backgroundColor: Colors.white24),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            _statRow(context, 'Annotated', annotated.toString(), Icons.check_circle_rounded, const Color(0xFF2E7D32)),
            const SizedBox(height: 12),
            _statRow(context, 'Skipped', skipped.toString(), Icons.redo_rounded, Colors.amber),
            const SizedBox(height: 12),
            _statRow(context, 'Remaining', (total - annotated - skipped).toString(), Icons.hourglass_empty_rounded, Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _statRow(BuildContext context, String label, String value, IconData icon, Color color) {
    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        trailing: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      ),
    );
  }
}

Future<void> exportToCsv(BuildContext context, List<Comment> comments) async {
  final annotated = comments.where((c) => c.isAnnotated || c.isSkipped).toList();
  if (annotated.isEmpty) return;
  List<List<dynamic>> rows = [["ID", "Text", "Language", "Severity", "Hate Type", "Target", "Implicit", "Sarcasm", "Timestamp"]];
  for (var c in annotated) {
    rows.add([c.id, c.text, c.langType, c.severity ?? "", c.hateType ?? "", c.target ?? "", c.isImplicit ? 1 : 0, c.isSarcasm ? 1 : 0, c.annotatedAt?.toIso8601String() ?? ""]);
  }
  String csv = const ListToCsvConverter().convert(rows);
  try {
    if (Platform.isLinux) {
      final directory = await getApplicationDocumentsDirectory();
      final path = "${directory.path}/ToxicLens_Export_${DateTime.now().millisecondsSinceEpoch}.csv";
      final file = File(path);
      await file.writeAsString(csv);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('File saved to Documents: $path'), duration: const Duration(seconds: 5)));
      }
    } else {
      final directory = await getTemporaryDirectory();
      final path = "${directory.path}/ToxicLens_Export.csv";
      final file = File(path);
      await file.writeAsString(csv);
      await Share.shareXFiles([XFile(path)], text: 'ToxicLens Exported Data');
    }
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export failed: $e')));
  }
}
