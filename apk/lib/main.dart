import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _background = Color(0xFF10151D);
const _surface = Color(0xFF1A222D);
const _surfaceRaised = Color(0xFF202B38);
const _accent = Color(0xFF65E0C1);
const _muted = Color(0xFF9BA9B9);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PdfCanvasApp());
}

class PdfCanvasApp extends StatelessWidget {
  const PdfCanvasApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PDF Canvas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: const ColorScheme.dark(
          primary: _accent,
          surface: _surface,
          onPrimary: Color(0xFF0B211C),
        ),
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
        ),
        useMaterial3: true,
      ),
      home: const WorkspaceScreen(),
    );
  }
}

class _PdfDocument {
  _PdfDocument({
    required this.name,
    required this.path,
    required this.position,
  });

  final String name;
  final String path;
  Offset position;
}

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({super.key});

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  static const _canvasSize = Size(1600, 1300);
  static const _notesKey = 'workspace_notes';

  final List<_PdfDocument> _documents = [];
  String _notes = '';
  bool _isPickingFiles = false;

  @override
  void initState() {
    super.initState();
    _restoreNotes();
  }

  Future<void> _restoreNotes() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _notes = preferences.getString(_notesKey) ?? '');
  }

  Future<void> _pickPdfs() async {
    if (_isPickingFiles) return;
    setState(() => _isPickingFiles = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        allowMultiple: true,
      );
      if (result == null || !mounted) return;

      final existingPaths = _documents.map((document) => document.path).toSet();
      final newDocuments = <_PdfDocument>[];
      for (final file in result.files) {
        final path = file.path;
        if (path == null) {
          throw StateError('Could not access "${file.name}". Please select it again.');
        }
        if (existingPaths.add(path)) {
          final index = _documents.length + newDocuments.length;
          newDocuments.add(
            _PdfDocument(
              name: file.name,
              path: path,
              position: Offset(
                28 + (index % 10) * 34,
                30 + (index % 10) * 38,
              ),
            ),
          );
        }
      }

      if (newDocuments.isNotEmpty) {
        setState(() => _documents.addAll(newDocuments));
      }
    } catch (error) {
      if (mounted) _showMessage('Could not open PDFs: $error');
    } finally {
      if (mounted) setState(() => _isPickingFiles = false);
    }
  }

  Future<void> _editNotes() async {
    final controller = TextEditingController(text: _notes);
    final updatedNotes = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _surface,
        title: const Text('Canvas notes'),
        content: SizedBox(
          width: 440,
          height: 260,
          child: TextField(
            controller: controller,
            autofocus: true,
            expands: true,
            maxLines: null,
            minLines: null,
            textAlignVertical: TextAlignVertical.top,
            decoration: const InputDecoration(
              hintText: 'Jot down an idea, a reminder, or a reference…',
              border: OutlineInputBorder(),
              alignLabelWithHint: true,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save note'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (updatedNotes == null || !mounted) return;
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_notesKey, updatedNotes);
      if (mounted) setState(() => _notes = updatedNotes);
    } catch (error) {
      if (mounted) _showMessage('Could not save your note: $error');
    }
  }

  void _moveDocument(_PdfDocument document, Offset delta) {
    setState(() {
      document.position = Offset(
        (document.position.dx + delta.dx)
            .clamp(0, _canvasSize.width - 360)
            .toDouble(),
        (document.position.dy + delta.dy)
            .clamp(0, _canvasSize.height - 520)
            .toDouble(),
      );
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _Toolbar(
              documentCount: _documents.length,
              hasNotes: _notes.isNotEmpty,
              isPickingFiles: _isPickingFiles,
              onOpenPdfs: _pickPdfs,
              onEditNotes: _editNotes,
            ),
            Expanded(child: _buildCanvas()),
          ],
        ),
      ),
    );
  }

  Widget _buildCanvas() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final canvasWidth =
            math.max(_canvasSize.width, constraints.maxWidth).toDouble();
        final canvasHeight =
            math.max(_canvasSize.height, constraints.maxHeight).toDouble();

        return Scrollbar(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: canvasWidth,
                height: canvasHeight,
                child: CustomPaint(
                  painter: const _CanvasGridPainter(),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (_documents.isEmpty)
                        Positioned(
                          left: 36,
                          top: 38,
                          child: _EmptyCanvas(onOpenPdfs: _pickPdfs),
                        ),
                      for (final document in _documents)
                        Positioned(
                          left: document.position.dx,
                          top: document.position.dy,
                          child: _PdfCard(
                            key: ValueKey(document.path),
                            document: document,
                            onMove: (delta) => _moveDocument(document, delta),
                            onClose: () => setState(() => _documents.remove(document)),
                          ),
                        ),
                      if (_notes.isNotEmpty)
                        Positioned(
                          left: _notePosition.dx,
                          top: _notePosition.dy,
                          child: _StickyNote(
                            notes: _notes,
                            onMove: (delta) {
                              setState(() {
                                _notePosition = Offset(
                                  (_notePosition.dx + delta.dx)
                                      .clamp(0, canvasWidth - 340)
                                      .toDouble(),
                                  (_notePosition.dy + delta.dy)
                                      .clamp(0, canvasHeight - 280)
                                      .toDouble(),
                                );
                              });
                            },
                            onEdit: _editNotes,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Offset _notePosition = const Offset(420, 34);
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.documentCount,
    required this.hasNotes,
    required this.isPickingFiles,
    required this.onOpenPdfs,
    required this.onEditNotes,
  });

  final int documentCount;
  final bool hasNotes;
  final bool isPickingFiles;
  final VoidCallback onOpenPdfs;
  final VoidCallback onEditNotes;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 76,
      padding: const EdgeInsets.symmetric(horizontal: 18),
      decoration: const BoxDecoration(
        color: _surface,
        border: Border(bottom: BorderSide(color: Color(0xFF2A3542))),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final showLabels = constraints.maxWidth >= 420;
          return Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child:
                    const Icon(Icons.dashboard_customize_rounded, color: _accent),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'PDF CANVAS',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Your documents, in one space',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: _muted, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (showLabels && documentCount > 0) ...[
                _CountBadge(count: documentCount),
                const SizedBox(width: 8),
              ],
              IconButton(
                tooltip: hasNotes ? 'Edit canvas note' : 'Add a canvas note',
                onPressed: onEditNotes,
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  hasNotes
                      ? Icons.sticky_note_2_rounded
                      : Icons.note_add_outlined,
                  color: hasNotes ? _accent : Colors.white,
                ),
              ),
              const SizedBox(width: 4),
              if (showLabels)
                FilledButton.icon(
                  onPressed: isPickingFiles ? null : onOpenPdfs,
                  icon: isPickingFiles
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_rounded, size: 19),
                  label: const Text('Open PDFs'),
                )
              else
                IconButton.filled(
                  tooltip: 'Open PDFs',
                  onPressed: isPickingFiles ? null : onOpenPdfs,
                  icon: isPickingFiles
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.add_rounded),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _surfaceRaised,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        '$count ${count == 1 ? 'PDF' : 'PDFs'}',
        style: const TextStyle(fontSize: 11, color: _muted),
      ),
    );
  }
}

class _EmptyCanvas extends StatelessWidget {
  const _EmptyCanvas({required this.onOpenPdfs});

  final VoidCallback onOpenPdfs;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 320,
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF354454)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.auto_awesome_rounded, color: _accent, size: 30),
          const SizedBox(height: 20),
          const Text(
            'Make room for ideas.',
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 9),
          const Text(
            'Open a few PDFs to lay them out on your canvas. Drag their headers to arrange your workspace.',
            style: TextStyle(color: _muted, height: 1.5),
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onOpenPdfs,
            icon: const Icon(Icons.upload_file_rounded),
            label: const Text('Choose PDF files'),
          ),
        ],
      ),
    );
  }
}

class _PdfCard extends StatelessWidget {
  const _PdfCard({
    super.key,
    required this.document,
    required this.onMove,
    required this.onClose,
  });

  final _PdfDocument document;
  final ValueChanged<Offset> onMove;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 344,
      height: 492,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFF384655)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          GestureDetector(
            onPanUpdate: (details) => onMove(details.delta),
            child: Container(
              height: 56,
              padding: const EdgeInsets.only(left: 14, right: 7),
              color: _surfaceRaised,
              child: Row(
                children: [
                  const Icon(Icons.drag_indicator_rounded, color: _muted, size: 19),
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.picture_as_pdf_rounded,
                    color: Color(0xFFFF8077),
                    size: 18,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      document.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close PDF',
                    onPressed: onClose,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: PdfViewer.file(
              document.path,
              params: const PdfViewerParams(
                backgroundColor: Colors.white,
                margin: 10,
              ),
            ),
          ),
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: const BoxDecoration(
              color: _surfaceRaised,
              border: Border(top: BorderSide(color: Color(0xFF303C4B))),
            ),
            child: const Row(
              children: [
                Icon(Icons.pinch_rounded, color: _accent, size: 16),
                SizedBox(width: 7),
                Text(
                  'Pinch to zoom · Drag header to move',
                  style: TextStyle(color: _muted, fontSize: 10),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StickyNote extends StatelessWidget {
  const _StickyNote({
    required this.notes,
    required this.onMove,
    required this.onEdit,
  });

  final String notes;
  final ValueChanged<Offset> onMove;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 312,
      height: 248,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFF29382F),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF536B59)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 22,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onPanUpdate: (details) => onMove(details.delta),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              color: const Color(0xFF34473A),
              child: Row(
                children: [
                  const Icon(Icons.sticky_note_2_rounded, color: _accent, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Canvas note',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit note',
                    onPressed: onEdit,
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: SingleChildScrollView(
                child: Text(
                  notes,
                  style: const TextStyle(
                    color: Color(0xFFE4EFE4),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CanvasGridPainter extends CustomPainter {
  const _CanvasGridPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF28323D)
      ..strokeWidth = 1.5;
    const spacing = 26.0;
    for (double x = spacing; x < size.width; x += spacing) {
      for (double y = spacing; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
