import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

const Uuid _uuid = Uuid();

enum ShapeType { rectangle, oval, polygon }

enum ToolMode { select, pan, drawRectangle, drawOval, drawPolygon }

class AnnotationDocument {
  AnnotationDocument({
    this.imageSize,
    required this.shapes,
  });

  final Size? imageSize;
  final List<AnnotationShape> shapes;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'imageSize': imageSize == null
            ? null
            : <String, dynamic>{'width': imageSize!.width, 'height': imageSize!.height},
        'shapes': shapes.map((s) => s.toJson()).toList(),
      };

  static AnnotationDocument fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic>? size = json['imageSize'] as Map<String, dynamic>?;
    final List<dynamic> raw = json['shapes'] as List<dynamic>? ?? <dynamic>[];
    return AnnotationDocument(
      imageSize: size == null
          ? null
          : Size(
              (size['width'] as num).toDouble(),
              (size['height'] as num).toDouble(),
            ),
      shapes: raw.map((e) => AnnotationShape.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }
}

abstract class AnnotationShape {
  AnnotationShape({
    String? id,
    required this.type,
    Color? color,
    required this.strokeWidth,
    this.label,
  })  : id = id ?? _uuid.v4(),
        color = color ?? Colors.redAccent;

  final String id;
  final ShapeType type;
  final Color color;
  final double strokeWidth;
  final String? label;

  Rect get boundingBox;

  AnnotationShape moveBy(Offset delta);
  AnnotationShape resizeFromHandle(int handleIndex, Offset newPosition);

  Map<String, dynamic> toJson();

  static AnnotationShape fromJson(Map<String, dynamic> json) {
    final String typeStr = json['type'] as String;
    switch (typeStr) {
      case 'rectangle':
        return RectShape.fromJson(json);
      case 'oval':
        return OvalShape.fromJson(json);
      case 'polygon':
        return PolygonShape.fromJson(json);
      default:
        throw ArgumentError('Unknown shape type: $typeStr');
    }
  }
}

class RectShape extends AnnotationShape {
  RectShape({
    super.id,
    required this.rect,
    super.strokeWidth = 2.0,
    super.color,
    super.label,
  }) : super(type: ShapeType.rectangle);

  final Rect rect;

  @override
  Rect get boundingBox => rect.normalized();

  @override
  RectShape moveBy(Offset delta) => RectShape(
        id: id,
        rect: rect.shift(delta),
        strokeWidth: strokeWidth,
        color: color,
        label: label,
      );

  @override
  RectShape resizeFromHandle(int handleIndex, Offset newPosition) {
    // 0: tl, 1: tr, 2: br, 3: bl
    Rect r = rect;
    switch (handleIndex) {
      case 0:
        r = Rect.fromLTRB(newPosition.dx, newPosition.dy, r.right, r.bottom);
        break;
      case 1:
        r = Rect.fromLTRB(r.left, newPosition.dy, newPosition.dx, r.bottom);
        break;
      case 2:
        r = Rect.fromLTRB(r.left, r.top, newPosition.dx, newPosition.dy);
        break;
      case 3:
        r = Rect.fromLTRB(newPosition.dx, r.top, r.right, newPosition.dy);
        break;
    }
    return RectShape(
      id: id,
      rect: r,
      strokeWidth: strokeWidth,
      color: color,
      label: label,
    );
  }

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': 'rectangle',
        'rect': <String, dynamic>{
          'left': rect.left,
          'top': rect.top,
          'right': rect.right,
          'bottom': rect.bottom,
        },
        'strokeWidth': strokeWidth,
        'color': color.value,
        'label': label,
      };

  static RectShape fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> r = json['rect'] as Map<String, dynamic>;
    return RectShape(
      id: json['id'] as String?,
      rect: Rect.fromLTRB(
        (r['left'] as num).toDouble(),
        (r['top'] as num).toDouble(),
        (r['right'] as num).toDouble(),
        (r['bottom'] as num).toDouble(),
      ),
      strokeWidth: (json['strokeWidth'] as num).toDouble(),
      color: Color(json['color'] as int),
      label: json['label'] as String?,
    );
  }
}

class OvalShape extends AnnotationShape {
  OvalShape({
    super.id,
    required this.rect,
    super.strokeWidth = 2.0,
    super.color,
    super.label,
  }) : super(type: ShapeType.oval);

  final Rect rect;

  @override
  Rect get boundingBox => rect.normalized();

  @override
  OvalShape moveBy(Offset delta) => OvalShape(
        id: id,
        rect: rect.shift(delta),
        strokeWidth: strokeWidth,
        color: color,
        label: label,
      );

  @override
  OvalShape resizeFromHandle(int handleIndex, Offset newPosition) {
    Rect r = rect;
    switch (handleIndex) {
      case 0:
        r = Rect.fromLTRB(newPosition.dx, newPosition.dy, r.right, r.bottom);
        break;
      case 1:
        r = Rect.fromLTRB(r.left, newPosition.dy, newPosition.dx, r.bottom);
        break;
      case 2:
        r = Rect.fromLTRB(r.left, r.top, newPosition.dx, newPosition.dy);
        break;
      case 3:
        r = Rect.fromLTRB(newPosition.dx, r.top, r.right, newPosition.dy);
        break;
    }
    return OvalShape(
      id: id,
      rect: r,
      strokeWidth: strokeWidth,
      color: color,
      label: label,
    );
  }

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': 'oval',
        'rect': <String, dynamic>{
          'left': rect.left,
          'top': rect.top,
          'right': rect.right,
          'bottom': rect.bottom,
        },
        'strokeWidth': strokeWidth,
        'color': color.value,
        'label': label,
      };

  static OvalShape fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> r = json['rect'] as Map<String, dynamic>;
    return OvalShape(
      id: json['id'] as String?,
      rect: Rect.fromLTRB(
        (r['left'] as num).toDouble(),
        (r['top'] as num).toDouble(),
        (r['right'] as num).toDouble(),
        (r['bottom'] as num).toDouble(),
      ),
      strokeWidth: (json['strokeWidth'] as num).toDouble(),
      color: Color(json['color'] as int),
      label: json['label'] as String?,
    );
  }
}

class PolygonShape extends AnnotationShape {
  PolygonShape({
    super.id,
    required this.points,
    super.strokeWidth = 2.0,
    super.color,
    super.label,
  }) : super(type: ShapeType.polygon);

  final List<Offset> points;

  @override
  Rect get boundingBox => _computeBounds(points);

  @override
  PolygonShape moveBy(Offset delta) => PolygonShape(
        id: id,
        points: points.map((p) => p + delta).toList(growable: false),
        strokeWidth: strokeWidth,
        color: color,
        label: label,
      );

  @override
  PolygonShape resizeFromHandle(int handleIndex, Offset newPosition) {
    final List<Offset> newPoints = List<Offset>.from(points);
    if (handleIndex >= 0 && handleIndex < newPoints.length) {
      newPoints[handleIndex] = newPosition;
    }
    return PolygonShape(
      id: id,
      points: newPoints,
      strokeWidth: strokeWidth,
      color: color,
      label: label,
    );
  }

  @override
  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'type': 'polygon',
        'points': points
            .map((p) => <String, dynamic>{'x': p.dx, 'y': p.dy})
            .toList(growable: false),
        'strokeWidth': strokeWidth,
        'color': color.value,
        'label': label,
      };

  static PolygonShape fromJson(Map<String, dynamic> json) {
    final List<dynamic> pts = json['points'] as List<dynamic>;
    return PolygonShape(
      id: json['id'] as String?,
      points: pts
          .map((e) => Offset(
                (e['x'] as num).toDouble(),
                (e['y'] as num).toDouble(),
              ))
          .toList(growable: false),
      strokeWidth: (json['strokeWidth'] as num).toDouble(),
      color: Color(json['color'] as int),
      label: json['label'] as String?,
    );
  }
}

Rect _computeBounds(List<Offset> points) {
  if (points.isEmpty) return Rect.zero;
  double minX = points.first.dx;
  double maxX = points.first.dx;
  double minY = points.first.dy;
  double maxY = points.first.dy;
  for (final Offset p in points.skip(1)) {
    if (p.dx < minX) minX = p.dx;
    if (p.dx > maxX) maxX = p.dx;
    if (p.dy < minY) minY = p.dy;
    if (p.dy > maxY) maxY = p.dy;
  }
  return Rect.fromLTRB(minX, minY, maxX, maxY);
}

extension RectNormalize on Rect {
  Rect normalized() => Rect.fromLTRB(
        left <= right ? left : right,
        top <= bottom ? top : bottom,
        left <= right ? right : left,
        top <= bottom ? bottom : top,
      );
}
