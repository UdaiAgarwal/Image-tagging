import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/shape.dart';

class AnnotationCanvas extends StatefulWidget {
  const AnnotationCanvas({
    super.key,
    required this.image,
    required this.shapes,
    required this.tool,
    required this.onAddShape,
    required this.onUpdateShape,
    required this.onDeleteShape,
  });

  final ui.Image image;
  final List<AnnotationShape> shapes;
  final ToolMode tool;
  final void Function(AnnotationShape shape) onAddShape;
  final void Function(AnnotationShape shape) onUpdateShape;
  final void Function(String id) onDeleteShape;

  @override
  State<AnnotationCanvas> createState() => _AnnotationCanvasState();
}

class _AnnotationCanvasState extends State<AnnotationCanvas> {
  final TransformationController _transformController = TransformationController();

  String? _activeShapeId;
  int? _activeHandleIndex; // null = whole shape move; else handle idx
  Offset? _dragStartScene;

  // For drawing during gesture
  Rect? _draftRect;
  Rect? _draftOvalRect;
  List<Offset> _draftPolygon = <Offset>[];

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  Offset _toScene(Offset localPosition) {
    return _transformController.toScene(localPosition);
  }

  @override
  Widget build(BuildContext context) {
    final Size imageSize = Size(widget.image.width.toDouble(), widget.image.height.toDouble());

    return Stack(
      children: [
        InteractiveViewer(
          transformationController: _transformController,
          panEnabled: widget.tool == ToolMode.pan,
          scaleEnabled: true,
          minScale: 0.1,
          maxScale: 20,
          boundaryMargin: const EdgeInsets.all(2000),
          child: SizedBox(
            width: imageSize.width,
            height: imageSize.height,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: _onTapDown,
              onPanStart: _onPanStart,
              onPanUpdate: _onPanUpdate,
              onPanEnd: _onPanEnd,
              child: CustomPaint(
                painter: _ImageAndShapesPainter(
                  image: widget.image,
                  shapes: widget.shapes,
                  activeShapeId: _activeShapeId,
                  draftRect: _draftRect,
                  draftOvalRect: _draftOvalRect,
                  draftPolygon: _draftPolygon,
                ),
              ),
            ),
          ),
        ),
        if (widget.tool == ToolMode.drawPolygon && _draftPolygon.isNotEmpty)
          Positioned(
            right: 16,
            bottom: 16,
            child: FloatingActionButton.extended(
              onPressed: _finishPolygon,
              label: const Text('Finish polygon'),
              icon: const Icon(Icons.check),
            ),
          ),
        if (_activeShapeId != null)
          Positioned(
            right: 16,
            top: 16,
            child: Column(
              children: [
                FloatingActionButton.small(
                  heroTag: 'delete',
                  tooltip: 'Delete selected',
                  onPressed: () {
                    final String id = _activeShapeId!;
                    setState(() {
                      _activeHandleIndex = null;
                      _activeShapeId = null;
                    });
                    widget.onDeleteShape(id);
                  },
                  child: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _onTapDown(TapDownDetails details) {
    final Offset scene = _toScene(details.localPosition);

    if (widget.tool == ToolMode.drawPolygon) {
      setState(() {
        _draftPolygon = List<Offset>.from(_draftPolygon)..add(scene);
      });
      return;
    }

    if (widget.tool == ToolMode.select) {
      _hitTestShapes(scene);
    }
  }

  void _onPanStart(DragStartDetails details) {
    final Offset scene = _toScene(details.localPosition);
    _dragStartScene = scene;

    switch (widget.tool) {
      case ToolMode.drawRectangle:
        setState(() {
          _draftRect = Rect.fromPoints(scene, scene);
        });
        break;
      case ToolMode.drawOval:
        setState(() {
          _draftOvalRect = Rect.fromPoints(scene, scene);
        });
        break;
      case ToolMode.select:
        _hitTestShapes(scene);
        break;
      case ToolMode.drawPolygon:
      case ToolMode.pan:
        // handled elsewhere
        break;
    }
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final Offset scene = _toScene(details.localPosition);

    switch (widget.tool) {
      case ToolMode.drawRectangle:
        setState(() {
          _draftRect = Rect.fromPoints(_dragStartScene!, scene);
        });
        break;
      case ToolMode.drawOval:
        setState(() {
          _draftOvalRect = Rect.fromPoints(_dragStartScene!, scene);
        });
        break;
      case ToolMode.select:
        _dragSelected(scene);
        break;
      case ToolMode.drawPolygon:
      case ToolMode.pan:
        break;
    }
  }

  void _onPanEnd(DragEndDetails details) {
    switch (widget.tool) {
      case ToolMode.drawRectangle:
        if (_draftRect != null && _draftRect!.size != Size.zero) {
          final Rect rect = _draftRect!.normalized();
          widget.onAddShape(RectShape(rect: rect));
        }
        setState(() {
          _draftRect = null;
        });
        break;
      case ToolMode.drawOval:
        if (_draftOvalRect != null && _draftOvalRect!.size != Size.zero) {
          final Rect rect = _draftOvalRect!.normalized();
          widget.onAddShape(OvalShape(rect: rect));
        }
        setState(() {
          _draftOvalRect = null;
        });
        break;
      case ToolMode.select:
        _activeHandleIndex = null;
        _dragStartScene = null;
        break;
      case ToolMode.drawPolygon:
      case ToolMode.pan:
        break;
    }
  }

  void _finishPolygon() {
    if (_draftPolygon.length >= 3) {
      widget.onAddShape(PolygonShape(points: List<Offset>.from(_draftPolygon)));
    }
    setState(() {
      _draftPolygon = <Offset>[];
    });
  }

  void _hitTestShapes(Offset scene) {
    // Check handles first
    for (final AnnotationShape shape in widget.shapes.reversed) {
      final int handleIdx = _hitTestHandles(shape, scene);
      if (handleIdx != -1) {
        setState(() {
          _activeShapeId = shape.id;
          _activeHandleIndex = handleIdx;
          _dragStartScene = scene;
        });
        return;
      }
    }

    // Then shape body
    for (final AnnotationShape shape in widget.shapes.reversed) {
      if (_pointInShape(shape, scene)) {
        setState(() {
          _activeShapeId = shape.id;
          _activeHandleIndex = null;
          _dragStartScene = scene;
        });
        return;
      }
    }

    // Nothing hit
    setState(() {
      _activeShapeId = null;
      _activeHandleIndex = null;
      _dragStartScene = null;
    });
  }

  void _dragSelected(Offset scene) {
    if (_activeShapeId == null) return;
    final int idx = widget.shapes.indexWhere((s) => s.id == _activeShapeId);
    if (idx == -1) return;
    final AnnotationShape shape = widget.shapes[idx];

    if (_activeHandleIndex != null) {
      final AnnotationShape resized = shape.resizeFromHandle(_activeHandleIndex!, scene);
      widget.onUpdateShape(resized);
    } else if (_dragStartScene != null) {
      final Offset delta = scene - _dragStartScene!;
      final AnnotationShape moved = shape.moveBy(delta);
      widget.onUpdateShape(moved);
      _dragStartScene = scene;
    }
  }

  int _hitTestHandles(AnnotationShape shape, Offset p) {
    const double r = 8.0; // handle radius
    if (shape is RectShape || shape is OvalShape) {
      final Rect bb = shape.boundingBox;
      final List<Offset> handles = <Offset>[
        bb.topLeft,
        bb.topRight,
        bb.bottomRight,
        bb.bottomLeft,
      ];
      for (int i = 0; i < handles.length; i++) {
        if ((handles[i] - p).distance <= r * 1.5) return i;
      }
    } else if (shape is PolygonShape) {
      for (int i = 0; i < shape.points.length; i++) {
        if ((shape.points[i] - p).distance <= r * 1.5) return i;
      }
    }
    return -1;
  }

  bool _pointInShape(AnnotationShape shape, Offset p) {
    if (shape is RectShape) {
      return shape.boundingBox.contains(p);
    }
    if (shape is OvalShape) {
      final Rect r = shape.boundingBox;
      final double rx = r.width / 2;
      final double ry = r.height / 2;
      if (rx == 0 || ry == 0) return false;
      final double cx = r.left + rx;
      final double cy = r.top + ry;
      final double dx = (p.dx - cx) / rx;
      final double dy = (p.dy - cy) / ry;
      return dx * dx + dy * dy <= 1.0;
    }
    if (shape is PolygonShape) {
      bool inside = false;
      for (int i = 0, j = shape.points.length - 1; i < shape.points.length; j = i++) {
        final Offset pi = shape.points[i];
        final Offset pj = shape.points[j];
        final bool intersect = ((pi.dy > p.dy) != (pj.dy > p.dy)) &&
            (p.dx < (pj.dx - pi.dx) * (p.dy - pi.dy) / (pj.dy - pi.dy + 0.000001) + pi.dx);
        if (intersect) inside = !inside;
      }
      return inside;
    }
    return false;
  }
}

class _ImageAndShapesPainter extends CustomPainter {
  _ImageAndShapesPainter({
    required this.image,
    required this.shapes,
    required this.activeShapeId,
    required this.draftRect,
    required this.draftOvalRect,
    required this.draftPolygon,
  });

  final ui.Image image;
  final List<AnnotationShape> shapes;
  final String? activeShapeId;
  final Rect? draftRect;
  final Rect? draftOvalRect;
  final List<Offset> draftPolygon;

  @override
  void paint(Canvas canvas, Size size) {
    // Draw base image
    final Paint imgPaint = Paint();
    canvas.drawImage(image, Offset.zero, imgPaint);

    // Draw existing shapes
    for (final AnnotationShape shape in shapes) {
      final bool isActive = shape.id == activeShapeId;
      _drawShape(canvas, shape, isActive: isActive);
    }

    // Draw drafts
    if (draftRect != null) {
      _drawRect(canvas, draftRect!, Colors.blueAccent, 2, dashed: true);
    }
    if (draftOvalRect != null) {
      _drawOval(canvas, draftOvalRect!, Colors.blueAccent, 2, dashed: true);
    }
    if (draftPolygon.isNotEmpty) {
      _drawPolygon(canvas, draftPolygon, Colors.blueAccent, 2, closed: false, dashed: true);
      // Draw vertices
      final Paint vPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = Colors.blueAccent;
      for (final Offset p in draftPolygon) {
        canvas.drawCircle(p, 3.5, vPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ImageAndShapesPainter oldDelegate) {
    return image != oldDelegate.image ||
        shapes != oldDelegate.shapes ||
        activeShapeId != oldDelegate.activeShapeId ||
        draftRect != oldDelegate.draftRect ||
        draftOvalRect != oldDelegate.draftOvalRect ||
        draftPolygon != oldDelegate.draftPolygon;
  }

  void _drawShape(Canvas canvas, AnnotationShape shape, {required bool isActive}) {
    final Color color = isActive ? Colors.orange : shape.color;
    final double stroke = shape.strokeWidth;

    if (shape is RectShape) {
      _drawRect(canvas, shape.boundingBox, color, stroke);
      _drawHandles(canvas, shape.boundingBox, color, isPolygon: false, isActive: isActive);
    } else if (shape is OvalShape) {
      _drawOval(canvas, shape.boundingBox, color, stroke);
      _drawHandles(canvas, shape.boundingBox, color, isPolygon: false, isActive: isActive);
    } else if (shape is PolygonShape) {
      _drawPolygon(canvas, shape.points, color, stroke, closed: true);
      if (isActive) {
        final Paint vPaint = Paint()
          ..style = PaintingStyle.fill
          ..color = color;
        for (final Offset p in shape.points) {
          canvas.drawCircle(p, 4.5, vPaint);
        }
      }
    }
  }

  void _drawRect(Canvas canvas, Rect r, Color color, double stroke, {bool dashed = false}) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = color;
    if (!dashed) {
      canvas.drawRect(r, paint);
    } else {
      _drawDashedRect(canvas, r, paint);
    }
  }

  void _drawOval(Canvas canvas, Rect r, Color color, double stroke, {bool dashed = false}) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = color;
    if (!dashed) {
      canvas.drawOval(r, paint);
    } else {
      _drawDashedPath(canvas, Path()..addOval(r), paint);
    }
  }

  void _drawPolygon(Canvas canvas, List<Offset> points, Color color, double stroke,
      {required bool closed, bool dashed = false}) {
    if (points.length < 2) return;
    final Path path = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    if (closed) path.close();
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = color;
    if (!dashed) {
      canvas.drawPath(path, paint);
    } else {
      _drawDashedPath(canvas, path, paint);
    }
  }

  void _drawHandles(Canvas canvas, Rect r, Color color, {required bool isPolygon, required bool isActive}) {
    if (!isActive) return;
    final Paint handle = Paint()
      ..style = PaintingStyle.fill
      ..color = color;
    const double radius = 4.5;
    canvas.drawCircle(r.topLeft, radius, handle);
    canvas.drawCircle(r.topRight, radius, handle);
    canvas.drawCircle(r.bottomRight, radius, handle);
    canvas.drawCircle(r.bottomLeft, radius, handle);
  }

  void _drawDashedRect(Canvas canvas, Rect r, Paint paint) {
    final Path path = Path()
      ..addRect(r);
    _drawDashedPath(canvas, path, paint);
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint) {
    const double dashWidth = 6;
    const double dashSpace = 4;
    final PathMetrics metrics = path.computeMetrics();
    for (final PathMetric m in metrics) {
      double distance = 0.0;
      while (distance < m.length) {
        final double next = distance + dashWidth;
        final Path extractPath = m.extractPath(distance, next);
        canvas.drawPath(extractPath, paint);
        distance = next + dashSpace;
      }
    }
  }
}
