import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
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
    required this.id,
    required this.name,
    required this.path,
    required this.position,
    this.size = const Size(344, 520),
    this.pageNumber = 1,
    this.zoom,
  });

  final String id;
  final String name;
  final String path;
  Offset position;
  Size size;
  int pageNumber;
  double? zoom;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'path': path,
    'position': [position.dx, position.dy],
    'size': [size.width, size.height],
    'pageNumber': pageNumber,
    'zoom': zoom,
  };

  factory _PdfDocument.fromJson(Map<String, Object?> json) => _PdfDocument(
    id: json['id']! as String,
    name: json['name']! as String,
    path: json['path']! as String,
    position: _offsetFromJson(json['position'], const Offset(28, 30)),
    size: _sizeFromJson(json['size'], const Size(344, 520)),
    pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
    zoom: (json['zoom'] as num?)?.toDouble(),
  );
}

class _Workspace {
  _Workspace({
    required this.id,
    required this.name,
    List<_PdfDocument>? documents,
    this.notes = '',
    this.notePosition = const Offset(420, 34),
    this.canvasPosition = Offset.zero,
  }) : documents = documents ?? [];

  final String id;
  final String name;
  final List<_PdfDocument> documents;
  String notes;
  Offset notePosition;
  Offset canvasPosition;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'notes': notes,
    'notePosition': [notePosition.dx, notePosition.dy],
    'canvasPosition': [canvasPosition.dx, canvasPosition.dy],
    'documents': documents.map((document) => document.toJson()).toList(),
  };

  factory _Workspace.fromJson(Map<String, Object?> json) => _Workspace(
    id: json['id']! as String,
    name: json['name']! as String,
    notes: json['notes'] as String? ?? '',
    notePosition: _offsetFromJson(json['notePosition'], const Offset(420, 34)),
    canvasPosition: _offsetFromJson(json['canvasPosition'], Offset.zero),
    documents: (json['documents'] as List<Object?>? ?? [])
        .map((item) => _PdfDocument.fromJson(item! as Map<String, Object?>))
        .toList(),
  );
}

Offset _offsetFromJson(Object? value, Offset fallback) {
  if (value is List<Object?> &&
      value.length == 2 &&
      value[0] is num &&
      value[1] is num) {
    return Offset((value[0]! as num).toDouble(), (value[1]! as num).toDouble());
  }
  return fallback;
}

Size _sizeFromJson(Object? value, Size fallback) {
  if (value is List<Object?> &&
      value.length == 2 &&
      value[0] is num &&
      value[1] is num) {
    return Size((value[0]! as num).toDouble(), (value[1]! as num).toDouble());
  }
  return fallback;
}

class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({super.key});

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen>
    with WidgetsBindingObserver {
  static const _canvasSize = Size(1600, 1300);
  static const _workspacesKey = 'saved_workspaces';
  static const _activeWorkspaceKey = 'active_workspace';
  static const _minimumWindowSize = Size(280, 360);
  static const _maximumWindowSize = Size(760, 960);

  final List<_Workspace> _workspaces = [];
  final ScrollController _horizontalCanvasController = ScrollController();
  final ScrollController _verticalCanvasController = ScrollController();
  Timer? _saveTimer;
  SharedPreferences? _preferences;
  String? _activeWorkspaceId;
  int? _canvasPanPointer;
  Offset? _lastCanvasPointer;
  Size _canvasViewportSize = Size.zero;
  Size _canvasExtent = _canvasSize;
  bool _isRestoring = true;
  bool _isPickingFiles = false;

  _Workspace get _workspace =>
      _workspaces.firstWhere((workspace) => workspace.id == _activeWorkspaceId);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _horizontalCanvasController.addListener(_saveCanvasPosition);
    _verticalCanvasController.addListener(_saveCanvasPosition);
    _restoreWorkspaces();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _saveTimer?.cancel();
    _horizontalCanvasController
      ..removeListener(_saveCanvasPosition)
      ..dispose();
    _verticalCanvasController
      ..removeListener(_saveCanvasPosition)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_saveWorkspaces());
    }
  }

  Future<void> _restoreWorkspaces() async {
    try {
      _preferences = await SharedPreferences.getInstance();
      final saved = _preferences!.getString(_workspacesKey);
      if (saved != null) {
        final decoded = jsonDecode(saved) as List<Object?>;
        _workspaces.addAll(
          decoded.map(
            (item) => _Workspace.fromJson(item! as Map<String, Object?>),
          ),
        );
      }

      if (_workspaces.isEmpty) {
        _workspaces.add(
          _Workspace(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            name: 'My Workspace',
            notes: _preferences!.getString('workspace_notes') ?? '',
          ),
        );
      }

      final savedActiveId = _preferences!.getString(_activeWorkspaceKey);
      _activeWorkspaceId =
          _workspaces.any((workspace) => workspace.id == savedActiveId)
          ? savedActiveId
          : _workspaces.first.id;
      _isRestoring = false;
      if (mounted) setState(() {});
      _restoreCanvasPosition();
      _scheduleSave();
    } catch (error) {
      _isRestoring = false;
      if (mounted) {
        setState(() {
          _workspaces
            ..clear()
            ..add(_newWorkspace('My Workspace'));
          _activeWorkspaceId = _workspaces.first.id;
        });
        _showMessage('Could not restore saved workspace: $error');
      }
    }
  }

  void _saveCanvasPosition() {
    if (_isRestoring ||
        !_horizontalCanvasController.hasClients ||
        !_verticalCanvasController.hasClients) {
      return;
    }
    _workspace.canvasPosition = Offset(
      _horizontalCanvasController.offset,
      _verticalCanvasController.offset,
    );
    _scheduleSave();
  }

  void _restoreCanvasPosition() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_horizontalCanvasController.hasClients ||
          !_verticalCanvasController.hasClients) {
        return;
      }
      final position = _workspace.canvasPosition;
      _horizontalCanvasController.jumpTo(
        position.dx
            .clamp(0, _horizontalCanvasController.position.maxScrollExtent)
            .toDouble(),
      );
      _verticalCanvasController.jumpTo(
        position.dy
            .clamp(0, _verticalCanvasController.position.maxScrollExtent)
            .toDouble(),
      );
    });
  }

  void _scheduleSave() {
    if (_isRestoring || _activeWorkspaceId == null) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 450), _saveWorkspaces);
  }

  Future<void> _saveWorkspaces({bool showConfirmation = false}) async {
    _saveTimer?.cancel();
    if (_isRestoring || _activeWorkspaceId == null) return;
    try {
      _preferences ??= await SharedPreferences.getInstance();
      final saved = await _preferences!.setString(
        _workspacesKey,
        jsonEncode(_workspaces.map((workspace) => workspace.toJson()).toList()),
      );
      final savedActive = await _preferences!.setString(
        _activeWorkspaceKey,
        _activeWorkspaceId!,
      );
      if (!saved || !savedActive) {
        throw StateError('Storage did not confirm the workspace save.');
      }
      if (showConfirmation && mounted) _showMessage('Workspace saved');
    } catch (error) {
      if (mounted) _showMessage('Could not save workspace: $error');
    }
  }

  _Workspace _newWorkspace(String name) => _Workspace(
    id: DateTime.now().microsecondsSinceEpoch.toString(),
    name: name,
  );

  Future<void> _manageWorkspaces() async {
    final result = await showDialog<_WorkspaceDialogResult>(
      context: context,
      builder: (context) => _WorkspaceDialog(
        workspaces: _workspaces,
        activeWorkspaceId: _activeWorkspaceId,
      ),
    );
    if (!mounted || result == null) return;

    if (result.newWorkspaceName != null) {
      _workspace.canvasPosition = _currentCanvasPosition;
      final workspace = _newWorkspace(result.newWorkspaceName!);
      setState(() {
        _workspaces.add(workspace);
        _activeWorkspaceId = workspace.id;
      });
      _restoreCanvasPosition();
      _scheduleSave();
    } else if (result.workspaceId != null &&
        result.workspaceId != _activeWorkspaceId) {
      await _saveWorkspaces();
      setState(() {
        _workspace.canvasPosition = _currentCanvasPosition;
        _activeWorkspaceId = result.workspaceId;
      });
      _restoreCanvasPosition();
    }
  }

  Offset get _currentCanvasPosition => Offset(
    _horizontalCanvasController.hasClients
        ? _horizontalCanvasController.offset
        : _workspace.canvasPosition.dx,
    _verticalCanvasController.hasClients
        ? _verticalCanvasController.offset
        : _workspace.canvasPosition.dy,
  );

  Future<void> _pickPdfs() async {
    if (_isPickingFiles) return;
    setState(() => _isPickingFiles = true);
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );
      if (files.isEmpty || !mounted) return;

      final appDirectory = await getApplicationDocumentsDirectory();
      final pdfDirectory = Directory('${appDirectory.path}/pdf_canvas_files');
      await pdfDirectory.create(recursive: true);

      final newDocuments = <_PdfDocument>[];
      for (final file in files) {
        final id = DateTime.now().microsecondsSinceEpoch.toString();
        final safeName = file.name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
        final storedFile = File('${pdfDirectory.path}/$id-$safeName');
        if (file.path != null) {
          await File(file.path!).copy(storedFile.path);
        } else {
          await storedFile.writeAsBytes(await file.readAsBytes(), flush: true);
        }
        newDocuments.add(
          _PdfDocument(
            id: id,
            name: file.name,
            path: storedFile.path,
            position: Offset(
              28 +
                  ((_workspace.documents.length + newDocuments.length) % 10) *
                      34,
              30 +
                  ((_workspace.documents.length + newDocuments.length) % 10) *
                      38,
            ),
          ),
        );
      }

      if (newDocuments.isNotEmpty && mounted) {
        setState(() => _workspace.documents.addAll(newDocuments));
        _scheduleSave();
      }
    } catch (error) {
      if (mounted) _showMessage('Could not open PDFs: $error');
    } finally {
      if (mounted) setState(() => _isPickingFiles = false);
    }
  }

  Future<void> _editNotes() async {
    final controller = TextEditingController(text: _workspace.notes);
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
    setState(() => _workspace.notes = updatedNotes);
    _scheduleSave();
  }

  void _moveDocument(_PdfDocument document, Offset delta) {
    setState(() {
      document.position = Offset(
        (document.position.dx + delta.dx)
            .clamp(0, _canvasSize.width - document.size.width)
            .toDouble(),
        (document.position.dy + delta.dy)
            .clamp(0, _canvasSize.height - document.size.height)
            .toDouble(),
      );
    });
    _scheduleSave();
  }

  void _resizeDocument(_PdfDocument document, Offset delta) {
    setState(() {
      document.size = Size(
        (document.size.width + delta.dx)
            .clamp(
              _minimumWindowSize.width,
              math.min(
                _maximumWindowSize.width,
                _canvasSize.width - document.position.dx,
              ),
            )
            .toDouble(),
        (document.size.height + delta.dy)
            .clamp(
              _minimumWindowSize.height,
              math.min(
                _maximumWindowSize.height,
                _canvasSize.height - document.position.dy,
              ),
            )
            .toDouble(),
      );
    });
    _scheduleSave();
  }

  void _bringDocumentToFront(_PdfDocument document) {
    if (_workspace.documents.last == document) return;
    setState(() {
      _workspace.documents
        ..remove(document)
        ..add(document);
    });
    _scheduleSave();
  }

  void _closeDocument(_PdfDocument document) {
    setState(() => _workspace.documents.remove(document));
    _scheduleSave();
  }

  void _onCanvasPointerDown(PointerDownEvent event) {
    if (event.localPosition.dx >= _canvasViewportSize.width - 16 ||
        event.localPosition.dy >= _canvasViewportSize.height - 16 ||
        _isMinimapAt(event.localPosition)) {
      return;
    }
    if (_isCanvasObjectAt(event.localPosition + _currentCanvasPosition)) {
      return;
    }
    _canvasPanPointer = event.pointer;
    _lastCanvasPointer = event.localPosition;
  }

  Size get _minimapSize {
    final width = math.min(
      220.0,
      math.max(120.0, _canvasViewportSize.width * 0.36),
    );
    return Size(
      width,
      width / (_canvasExtent.width / _canvasExtent.height) + 44,
    );
  }

  bool _isMinimapAt(Offset position) {
    final size = _minimapSize;
    return Rect.fromLTWH(
      _canvasViewportSize.width - size.width - 16,
      _canvasViewportSize.height - size.height - 16,
      size.width,
      size.height,
    ).contains(position);
  }

  void _navigateFromMinimap(Offset normalizedPosition) {
    if (!_horizontalCanvasController.hasClients ||
        !_verticalCanvasController.hasClients) {
      return;
    }
    final horizontal = _horizontalCanvasController.position;
    final vertical = _verticalCanvasController.position;
    _horizontalCanvasController.jumpTo(
      (normalizedPosition.dx * _canvasExtent.width -
              _canvasViewportSize.width / 2)
          .clamp(horizontal.minScrollExtent, horizontal.maxScrollExtent)
          .toDouble(),
    );
    _verticalCanvasController.jumpTo(
      (normalizedPosition.dy * _canvasExtent.height -
              _canvasViewportSize.height / 2)
          .clamp(vertical.minScrollExtent, vertical.maxScrollExtent)
          .toDouble(),
    );
  }

  bool _isCanvasObjectAt(Offset canvasPosition) {
    final overDocument = _workspace.documents.any(
      (document) => Rect.fromLTWH(
        document.position.dx,
        document.position.dy,
        document.size.width,
        document.size.height,
      ).contains(canvasPosition),
    );
    final overNote =
        _workspace.notes.isNotEmpty &&
        Rect.fromLTWH(
          _workspace.notePosition.dx,
          _workspace.notePosition.dy,
          312,
          248,
        ).contains(canvasPosition);
    final overWelcome =
        _workspace.documents.isEmpty &&
        const Rect.fromLTWH(36, 38, 320, 260).contains(canvasPosition);
    return overDocument || overNote || overWelcome;
  }

  void _onCanvasPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent ||
        _isMinimapAt(event.localPosition) ||
        _isCanvasObjectAt(event.localPosition + _currentCanvasPosition)) {
      return;
    }

    if (_horizontalCanvasController.hasClients && event.scrollDelta.dx != 0) {
      final position = _horizontalCanvasController.position;
      _horizontalCanvasController.jumpTo(
        (_horizontalCanvasController.offset + event.scrollDelta.dx)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble(),
      );
    }
    if (_verticalCanvasController.hasClients && event.scrollDelta.dy != 0) {
      final position = _verticalCanvasController.position;
      _verticalCanvasController.jumpTo(
        (_verticalCanvasController.offset + event.scrollDelta.dy)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble(),
      );
    }
  }

  void _onCanvasPointerMove(PointerMoveEvent event) {
    if (event.pointer != _canvasPanPointer || _lastCanvasPointer == null) {
      return;
    }
    final delta = event.localPosition - _lastCanvasPointer!;
    _lastCanvasPointer = event.localPosition;
    if (_horizontalCanvasController.hasClients) {
      final position = _horizontalCanvasController.position;
      _horizontalCanvasController.jumpTo(
        (_horizontalCanvasController.offset - delta.dx)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble(),
      );
    }
    if (_verticalCanvasController.hasClients) {
      final position = _verticalCanvasController.position;
      _verticalCanvasController.jumpTo(
        (_verticalCanvasController.offset - delta.dy)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble(),
      );
    }
  }

  void _onCanvasPointerUp(PointerEvent event) {
    if (event.pointer != _canvasPanPointer) return;
    _canvasPanPointer = null;
    _lastCanvasPointer = null;
    _saveCanvasPosition();
  }

  void _moveNote(Offset delta, double canvasWidth, double canvasHeight) {
    setState(() {
      _workspace.notePosition = Offset(
        (_workspace.notePosition.dx + delta.dx)
            .clamp(0, canvasWidth - 340)
            .toDouble(),
        (_workspace.notePosition.dy + delta.dy)
            .clamp(0, canvasHeight - 280)
            .toDouble(),
      );
    });
    _scheduleSave();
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
              workspaceName: _isRestoring
                  ? 'Loading workspace…'
                  : _workspace.name,
              documentCount: _isRestoring ? 0 : _workspace.documents.length,
              hasNotes: !_isRestoring && _workspace.notes.isNotEmpty,
              isPickingFiles: _isPickingFiles,
              onOpenPdfs: _pickPdfs,
              onEditNotes: _editNotes,
              onManageWorkspaces: _manageWorkspaces,
              onSaveWorkspace: () => _saveWorkspaces(showConfirmation: true),
            ),
            Expanded(
              child: _isRestoring
                  ? const Center(child: CircularProgressIndicator())
                  : _buildCanvas(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCanvas() {
    return LayoutBuilder(
      builder: (context, constraints) {
        _canvasViewportSize = Size(constraints.maxWidth, constraints.maxHeight);
        final canvasWidth = math
            .max(_canvasSize.width, constraints.maxWidth)
            .toDouble();
        final canvasHeight = math
            .max(_canvasSize.height, constraints.maxHeight)
            .toDouble();
        _canvasExtent = Size(canvasWidth, canvasHeight);

        return Listener(
          behavior: HitTestBehavior.translucent,
          key: const Key('canvas-viewport'),
          onPointerDown: _onCanvasPointerDown,
          onPointerMove: _onCanvasPointerMove,
          onPointerUp: _onCanvasPointerUp,
          onPointerCancel: _onCanvasPointerUp,
          onPointerSignal: _onCanvasPointerSignal,
          child: Stack(
            children: [
              Scrollbar(
                controller: _verticalCanvasController,
                thumbVisibility: true,
                interactive: true,
                child: SingleChildScrollView(
                  controller: _verticalCanvasController,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Scrollbar(
                    controller: _horizontalCanvasController,
                    thumbVisibility: true,
                    interactive: true,
                    notificationPredicate: (notification) =>
                        notification.metrics.axis == Axis.horizontal,
                    child: SingleChildScrollView(
                      controller: _horizontalCanvasController,
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      child: SizedBox(
                        width: canvasWidth,
                        height: canvasHeight,
                        child: CustomPaint(
                          painter: const _CanvasGridPainter(),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              if (_workspace.documents.isEmpty)
                                Positioned(
                                  left: 36,
                                  top: 38,
                                  child: _EmptyCanvas(onOpenPdfs: _pickPdfs),
                                ),
                              for (final document in _workspace.documents)
                                Positioned(
                                  left: document.position.dx,
                                  top: document.position.dy,
                                  child: _PdfCard(
                                    key: ValueKey(document.id),
                                    document: document,
                                    onMove: (delta) =>
                                        _moveDocument(document, delta),
                                    onDragStart: () =>
                                        _bringDocumentToFront(document),
                                    onResize: (delta) =>
                                        _resizeDocument(document, delta),
                                    onClose: () => _closeDocument(document),
                                    onDocumentChanged: _scheduleSave,
                                  ),
                                ),
                              if (_workspace.notes.isNotEmpty)
                                Positioned(
                                  left: _workspace.notePosition.dx,
                                  top: _workspace.notePosition.dy,
                                  child: _StickyNote(
                                    notes: _workspace.notes,
                                    onMove: (delta) => _moveNote(
                                      delta,
                                      canvasWidth,
                                      canvasHeight,
                                    ),
                                    onEdit: _editNotes,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: _CanvasMinimap(
                  key: const Key('canvas-minimap'),
                  size: _minimapSize,
                  canvasSize: Size(canvasWidth, canvasHeight),
                  viewportSize: _canvasViewportSize,
                  horizontalController: _horizontalCanvasController,
                  verticalController: _verticalCanvasController,
                  documents: _workspace.documents,
                  hasNote: _workspace.notes.isNotEmpty,
                  notePosition: _workspace.notePosition,
                  onNavigate: _navigateFromMinimap,
                ),
              ),
              Positioned(
                left: 16,
                bottom: 13,
                child: Tooltip(
                  message: 'Made by @sjx · Dec 2026',
                  child: Text(
                    '© @sjx · Dec 2026',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.28),
                      fontSize: 10,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CanvasMinimap extends StatelessWidget {
  const _CanvasMinimap({
    super.key,
    required this.size,
    required this.canvasSize,
    required this.viewportSize,
    required this.horizontalController,
    required this.verticalController,
    required this.documents,
    required this.hasNote,
    required this.notePosition,
    required this.onNavigate,
  });

  final Size size;
  final Size canvasSize;
  final Size viewportSize;
  final ScrollController horizontalController;
  final ScrollController verticalController;
  final List<_PdfDocument> documents;
  final bool hasNote;
  final Offset notePosition;
  final ValueChanged<Offset> onNavigate;

  void _navigate(Offset localPosition, Size mapSize) {
    onNavigate(
      Offset(
        (localPosition.dx / mapSize.width).clamp(0, 1).toDouble(),
        (localPosition.dy / mapSize.height).clamp(0, 1).toDouble(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size.width,
      height: size.height,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: _surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF435365)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.map_outlined, color: _accent, size: 14),
              SizedBox(width: 6),
              Text(
                'CANVAS MAP',
                style: TextStyle(
                  color: _muted,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return Center(
                  child: AspectRatio(
                    aspectRatio: canvasSize.width / canvasSize.height,
                    child: LayoutBuilder(
                      builder: (context, mapConstraints) {
                        final mapSize = Size(
                          mapConstraints.maxWidth,
                          mapConstraints.maxHeight,
                        );
                        return MouseRegion(
                          cursor: SystemMouseCursors.move,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapDown: (details) =>
                                _navigate(details.localPosition, mapSize),
                            onPanStart: (details) =>
                                _navigate(details.localPosition, mapSize),
                            onPanUpdate: (details) =>
                                _navigate(details.localPosition, mapSize),
                            child: AnimatedBuilder(
                              animation: Listenable.merge([
                                horizontalController,
                                verticalController,
                              ]),
                              builder: (context, _) => CustomPaint(
                                size: mapSize,
                                painter: _CanvasMinimapPainter(
                                  canvasSize: canvasSize,
                                  viewportSize: viewportSize,
                                  canvasPosition: Offset(
                                    horizontalController.hasClients
                                        ? horizontalController.offset
                                        : 0,
                                    verticalController.hasClients
                                        ? verticalController.offset
                                        : 0,
                                  ),
                                  documents: documents,
                                  hasNote: hasNote,
                                  notePosition: notePosition,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _CanvasMinimapPainter extends CustomPainter {
  const _CanvasMinimapPainter({
    required this.canvasSize,
    required this.viewportSize,
    required this.canvasPosition,
    required this.documents,
    required this.hasNote,
    required this.notePosition,
  });

  final Size canvasSize;
  final Size viewportSize;
  final Offset canvasPosition;
  final List<_PdfDocument> documents;
  final bool hasNote;
  final Offset notePosition;

  @override
  void paint(Canvas canvas, Size size) {
    final mapRect = Offset.zero & size;
    final scale = math.min(
      mapRect.width / canvasSize.width,
      mapRect.height / canvasSize.height,
    );
    final scaledSize = Size(
      canvasSize.width * scale,
      canvasSize.height * scale,
    );
    final origin = Offset(
      (size.width - scaledSize.width) / 2,
      (size.height - scaledSize.height) / 2,
    );

    canvas.drawRRect(
      RRect.fromRectAndRadius(mapRect, const Radius.circular(6)),
      Paint()..color = const Color(0xFF111820),
    );
    canvas.save();
    canvas.clipRRect(
      RRect.fromRectAndRadius(mapRect, const Radius.circular(6)),
    );
    canvas.translate(origin.dx, origin.dy);
    canvas.scale(scale);

    final dotPaint = Paint()
      ..color = const Color(0xFF526273).withValues(alpha: 0.35);
    for (double x = 20; x < canvasSize.width; x += 80) {
      for (double y = 20; y < canvasSize.height; y += 80) {
        canvas.drawCircle(Offset(x, y), 5, dotPaint);
      }
    }

    for (final document in documents) {
      final rect = Rect.fromLTWH(
        document.position.dx,
        document.position.dy,
        document.size.width,
        document.size.height,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(16)),
        Paint()..color = const Color(0xFF72859A),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(16)),
        Paint()
          ..color = _accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5,
      );
    }

    if (hasNote) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(notePosition.dx, notePosition.dy, 312, 248),
          const Radius.circular(12),
        ),
        Paint()..color = const Color(0xFFFFCF70),
      );
    }

    final visibleRect = Rect.fromLTWH(
      canvasPosition.dx,
      canvasPosition.dy,
      math.min(viewportSize.width, canvasSize.width),
      math.min(viewportSize.height, canvasSize.height),
    );
    canvas.drawRect(
      visibleRect,
      Paint()..color = _accent.withValues(alpha: 0.12),
    );
    canvas.drawRect(
      visibleRect,
      Paint()
        ..color = _accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7,
    );
    canvas.restore();

    canvas.drawRRect(
      RRect.fromRectAndRadius(mapRect, const Radius.circular(6)),
      Paint()
        ..color = const Color(0xFF526273)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _CanvasMinimapPainter oldDelegate) => true;
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.workspaceName,
    required this.documentCount,
    required this.hasNotes,
    required this.isPickingFiles,
    required this.onOpenPdfs,
    required this.onEditNotes,
    required this.onManageWorkspaces,
    required this.onSaveWorkspace,
  });

  final String workspaceName;
  final int documentCount;
  final bool hasNotes;
  final bool isPickingFiles;
  final VoidCallback onOpenPdfs;
  final VoidCallback onEditNotes;
  final VoidCallback onManageWorkspaces;
  final VoidCallback onSaveWorkspace;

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
          final showLabels = constraints.maxWidth >= 540;
          final showWorkspaceName = constraints.maxWidth >= 700;
          return Row(
            children: [
              Container(
                width: 48,
                height: 40,
                decoration: BoxDecoration(
                  color: _accent.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.visibility_rounded, color: _accent, size: 20),
                    SizedBox(width: 2),
                    Text(
                      'PDF',
                      style: TextStyle(
                        color: _accent,
                        fontSize: 8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      showWorkspaceName ? workspaceName : 'PDF CANVAS',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: showWorkspaceName ? 0 : 1.2,
                      ),
                    ),
                    if (!showWorkspaceName)
                      const Text(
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
              if (showWorkspaceName)
                TextButton.icon(
                  onPressed: onManageWorkspaces,
                  icon: const Icon(Icons.dashboard_customize_rounded, size: 17),
                  label: const Text('Workspaces'),
                )
              else
                IconButton(
                  tooltip: 'Switch or create workspace',
                  onPressed: onManageWorkspaces,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.dashboard_customize_rounded),
                ),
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
              IconButton(
                tooltip: 'Save workspace',
                onPressed: onSaveWorkspace,
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.save_outlined),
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

class _WorkspaceDialogResult {
  const _WorkspaceDialogResult({this.workspaceId, this.newWorkspaceName});

  final String? workspaceId;
  final String? newWorkspaceName;
}

class _WorkspaceDialog extends StatefulWidget {
  const _WorkspaceDialog({
    required this.workspaces,
    required this.activeWorkspaceId,
  });

  final List<_Workspace> workspaces;
  final String? activeWorkspaceId;

  @override
  State<_WorkspaceDialog> createState() => _WorkspaceDialogState();
}

class _WorkspaceDialogState extends State<_WorkspaceDialog> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: _surface,
      title: const Text('Workspaces'),
      content: SizedBox(
        width: math.min(420, MediaQuery.sizeOf(context).width - 72),
        height: math.min(460, MediaQuery.sizeOf(context).height * 0.65),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                children: [
                  for (final workspace in widget.workspaces)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        workspace.id == widget.activeWorkspaceId
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_unchecked_rounded,
                        color: workspace.id == widget.activeWorkspaceId
                            ? _accent
                            : _muted,
                      ),
                      title: Text(workspace.name),
                      subtitle: Text(
                        '${workspace.documents.length} PDFs${workspace.notes.isEmpty ? '' : ' · Notes saved'}',
                      ),
                      onTap: () => Navigator.pop(
                        context,
                        _WorkspaceDialogResult(workspaceId: workspace.id),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('new-workspace-name'),
              controller: _nameController,
              maxLength: 40,
              decoration: const InputDecoration(
                labelText: 'New workspace name',
                hintText: 'e.g. Research project',
                border: OutlineInputBorder(),
                counterText: '',
              ),
              onSubmitted: (_) => _createWorkspace(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
        FilledButton.icon(
          onPressed: _createWorkspace,
          icon: const Icon(Icons.add_rounded, size: 18),
          label: const Text('Create'),
        ),
      ],
    );
  }

  void _createWorkspace() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(context, _WorkspaceDialogResult(newWorkspaceName: name));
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

class _PdfCard extends StatefulWidget {
  const _PdfCard({
    super.key,
    required this.document,
    required this.onMove,
    required this.onDragStart,
    required this.onResize,
    required this.onClose,
    required this.onDocumentChanged,
  });

  final _PdfDocument document;
  final ValueChanged<Offset> onMove;
  final VoidCallback onDragStart;
  final ValueChanged<Offset> onResize;
  final VoidCallback onClose;
  final VoidCallback onDocumentChanged;

  @override
  State<_PdfCard> createState() => _PdfCardState();
}

class _PdfCardState extends State<_PdfCard> {
  late final PdfViewerController _controller;
  int? _dragPointer;

  @override
  void initState() {
    super.initState();
    _controller = PdfViewerController()..addListener(_onViewerChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onViewerChanged);
    super.dispose();
  }

  void _onViewerChanged() {
    if (!_controller.isReady) return;
    final pageNumber = _controller.pageNumber;
    if (pageNumber != null && pageNumber != widget.document.pageNumber) {
      widget.document.pageNumber = pageNumber;
      widget.onDocumentChanged();
    }

    final zoom = _controller.currentZoom;
    if (zoom.isFinite &&
        (widget.document.zoom == null ||
            (widget.document.zoom! - zoom).abs() > 0.02)) {
      widget.document.zoom = zoom;
      widget.onDocumentChanged();
    }
  }

  void _onHeaderPointerDown(PointerDownEvent event) {
    _dragPointer = event.pointer;
    widget.onDragStart();
  }

  void _onHeaderPointerMove(PointerMoveEvent event) {
    if (event.pointer == _dragPointer) widget.onMove(event.delta);
  }

  void _onHeaderPointerEnd(PointerEvent event) {
    if (event.pointer == _dragPointer) _dragPointer = null;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.document.size.width,
      height: widget.document.size.height,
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
          Container(
            height: 56,
            color: _surfaceRaised,
            child: Row(
              children: [
                Expanded(
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: _onHeaderPointerDown,
                    onPointerMove: _onHeaderPointerMove,
                    onPointerUp: _onHeaderPointerEnd,
                    onPointerCancel: _onHeaderPointerEnd,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 14, right: 7),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.open_with_rounded,
                            color: _muted,
                            size: 19,
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.picture_as_pdf_rounded,
                            color: Color(0xFFFF8077),
                            size: 18,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              widget.document.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close PDF',
                  onPressed: widget.onClose,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
          ),
          Expanded(
            child: PdfViewer.file(
              widget.document.path,
              controller: _controller,
              initialPageNumber: widget.document.pageNumber,
              params: PdfViewerParams(
                backgroundColor: Colors.white,
                margin: 10,
                sizeDelegateProvider: PdfViewerSizeDelegateProviderLegacy(
                  calculateInitialZoom: (_, _, fitZoom, _) =>
                      widget.document.zoom ?? fitZoom,
                ),
                onPageChanged: (pageNumber) {
                  if (pageNumber != null &&
                      pageNumber != widget.document.pageNumber) {
                    widget.document.pageNumber = pageNumber;
                    widget.onDocumentChanged();
                  }
                },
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
            child: Row(
              children: [
                const Icon(Icons.pinch_rounded, color: _accent, size: 16),
                const SizedBox(width: 7),
                const Expanded(
                  child: Text(
                    'Scroll pages · Pinch to zoom · Drag title to move',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: _muted, fontSize: 10),
                  ),
                ),
                Tooltip(
                  message: 'Drag to resize this PDF window',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanUpdate: (details) => widget.onResize(details.delta),
                    child: const SizedBox(
                      width: 32,
                      height: 36,
                      child: Center(
                        child: Icon(
                          Icons.open_in_full_rounded,
                          color: _accent,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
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
                  const Icon(
                    Icons.sticky_note_2_rounded,
                    color: _accent,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Canvas note',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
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
