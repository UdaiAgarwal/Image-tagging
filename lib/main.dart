import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

import 'models/shape.dart';
import 'widgets/annotation_canvas.dart';

void main() {
  runApp(const ImageZoneTaggerApp());
}

class ImageZoneTaggerApp extends StatelessWidget {
  const ImageZoneTaggerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Image Zone Tagger',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ImagePicker _picker = ImagePicker();
  final Uuid _uuid = const Uuid();

  ui.Image? _image;
  Uint8List? _imageBytes;
  Size _imagePixelSize = const Size(0, 0);

  final List<AnnotationShape> _shapes = <AnnotationShape>[];
  ToolMode _tool = ToolMode.select;
  bool _isDrawingPolygon = false;

  Future<void> _pickImage() async {
    try {
      // Prefer gallery; on web this opens file chooser
      final XFile? file = await _picker.pickImage(source: ImageSource.gallery);
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      await _loadImageFromBytes(bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick image: $e')),
        );
      }
    }
  }

  Future<void> _importJson() async {
    try {
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result == null || result.files.isEmpty) return;
      final Uint8List? bytes = result.files.single.bytes;
      if (bytes == null) return;
      final String jsonStr = utf8.decode(bytes);
      final Map<String, dynamic> data = json.decode(jsonStr) as Map<String, dynamic>;
      final AnnotationDocument doc = AnnotationDocument.fromJson(data);
      setState(() {
        _shapes
          ..clear()
          ..addAll(doc.shapes);
        _imagePixelSize = doc.imageSize ?? _imagePixelSize;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Imported annotations from JSON.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  Future<void> _exportJson() async {
    try {
      final AnnotationDocument doc = AnnotationDocument(
        imageSize: _imagePixelSize == Size.zero ? null : _imagePixelSize,
        shapes: _shapes,
      );
      final String jsonStr = const JsonEncoder.withIndent('  ').convert(doc.toJson());
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Exported JSON'),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: SelectableText(jsonStr),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            )
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  Future<void> _loadImageFromBytes(Uint8List bytes) async {
    final Completer<ui.Image> completer = Completer<ui.Image>();
    ui.decodeImageFromList(bytes, (ui.Image img) {
      completer.complete(img);
    });
    final ui.Image img = await completer.future;
    setState(() {
      _image = img;
      _imageBytes = bytes;
      _imagePixelSize = Size(img.width.toDouble(), img.height.toDouble());
      _shapes.clear();
      _isDrawingPolygon = false;
      _tool = ToolMode.select;
    });
  }

  void _setTool(ToolMode mode) {
    setState(() {
      _tool = mode;
      _isDrawingPolygon = mode == ToolMode.drawPolygon;
    });
  }

  void _onAddShape(AnnotationShape shape) {
    setState(() {
      _shapes.add(shape);
    });
  }

  void _onUpdateShape(AnnotationShape updated) {
    final int idx = _shapes.indexWhere((s) => s.id == updated.id);
    if (idx != -1) {
      setState(() {
        _shapes[idx] = updated;
      });
    }
  }

  void _onDeleteShape(String id) {
    setState(() {
      _shapes.removeWhere((s) => s.id == id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isTablet = MediaQuery.of(context).size.shortestSide >= 600;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Image Zone Tagger'),
        actions: [
          IconButton(
            tooltip: 'Pick Image',
            onPressed: _pickImage,
            icon: const Icon(Icons.image_outlined),
          ),
          IconButton(
            tooltip: 'Import JSON',
            onPressed: _importJson,
            icon: const Icon(Icons.upload_file),
          ),
          IconButton(
            tooltip: 'Export JSON',
            onPressed: _exportJson,
            icon: const Icon(Icons.download),
          ),
        ],
      ),
      body: Row(
        children: [
          if (isTablet) _buildSideToolbar(),
          Expanded(
            child: _image == null
                ? _buildEmptyState()
                : AnnotationCanvas(
                    image: _image!,
                    shapes: _shapes,
                    tool: _tool,
                    onAddShape: _onAddShape,
                    onUpdateShape: _onUpdateShape,
                    onDeleteShape: _onDeleteShape,
                  ),
          ),
        ],
      ),
      bottomNavigationBar: isTablet ? null : _buildBottomToolbar(),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.image_outlined, size: 64),
          const SizedBox(height: 12),
          const Text('Pick an image to start tagging'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.file_open),
            label: const Text('Open Image'),
          )
        ],
      ),
    );
  }

  Widget _buildSideToolbar() {
    return Material(
      color: Theme.of(context).colorScheme.surfaceVariant,
      child: SizedBox(
        width: 80,
        child: Column(
          children: [
            const SizedBox(height: 12),
            _ToolIcon(
              selected: _tool == ToolMode.select,
              icon: Icons.touch_app,
              label: 'Select',
              onTap: () => _setTool(ToolMode.select),
            ),
            _ToolIcon(
              selected: _tool == ToolMode.pan,
              icon: Icons.pan_tool_alt,
              label: 'Pan',
              onTap: () => _setTool(ToolMode.pan),
            ),
            const Divider(),
            _ToolIcon(
              selected: _tool == ToolMode.drawRectangle,
              icon: Icons.crop_square,
              label: 'Rect',
              onTap: () => _setTool(ToolMode.drawRectangle),
            ),
            _ToolIcon(
              selected: _tool == ToolMode.drawOval,
              icon: Icons.circle_outlined,
              label: 'Oval',
              onTap: () => _setTool(ToolMode.drawOval),
            ),
            _ToolIcon(
              selected: _tool == ToolMode.drawPolygon,
              icon: Icons.change_history,
              label: 'Poly',
              onTap: () => _setTool(ToolMode.drawPolygon),
            ),
            const Spacer(),
            // Polygon "Finish" button is rendered inside the canvas overlay
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomToolbar() {
    return NavigationBar(
      selectedIndex: _tool.index,
      onDestinationSelected: (int idx) => _setTool(ToolMode.values[idx]),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.touch_app), label: 'Select'),
        NavigationDestination(icon: Icon(Icons.pan_tool_alt), label: 'Pan'),
        NavigationDestination(icon: Icon(Icons.crop_square), label: 'Rect'),
        NavigationDestination(icon: Icon(Icons.circle_outlined), label: 'Oval'),
        NavigationDestination(icon: Icon(Icons.change_history), label: 'Poly'),
      ],
    );
  }
}

class _ToolIcon extends StatelessWidget {
  const _ToolIcon({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.selected,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color bg = selected ? scheme.primaryContainer : Colors.transparent;
    final Color fg = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 64,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Icon(icon, color: fg),
              const SizedBox(height: 6),
              Text(label, style: TextStyle(color: fg, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}
