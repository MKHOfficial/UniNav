import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';

class FloorPlanPainter extends CustomPainter {
  final Map<String, dynamic>? route;
  final List<Map<String, dynamic>> nodes;
  final List<Map<String, dynamic>> edges;
  final List<Map<String, dynamic>> destinations;

  FloorPlanPainter({
    this.route,
    required this.nodes,
    required this.edges,
    required this.destinations,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final positions = <String, Offset>{};
    for (final node in nodes) {
      final id = node['id'];
      final x = node['x'];
      final y = node['y'];
      if (id is String && x is num && y is num) {
        positions[id] = Offset(
          x.toDouble() * size.width / 700,
          y.toDouble() * size.height / 480,
        );
      }
    }

    final corridorBorder = Paint()
      ..color = const Color(0xFFDCE5EF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.height * .08).clamp(14.0, 22.0).toDouble()
      ..strokeCap = StrokeCap.round;
    final corridorFill = Paint()
      ..color = const Color(0xFFF1F4F8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (size.height * .06).clamp(10.0, 16.0).toDouble()
      ..strokeCap = StrokeCap.round;

    for (final edge in edges) {
      final from = edge['from'];
      final to = edge['to'];
      if (from is! String || to is! String) continue;
      final start = positions[from];
      final end = positions[to];
      if (start == null || end == null) continue;
      canvas.drawLine(start, end, corridorBorder);
      canvas.drawLine(start, end, corridorFill);
    }

    final rawPath = route?['path'];
    final pathIds = rawPath is List
        ? rawPath.map((node) => node.toString()).toList()
        : <String>[];
    final hasValidPath =
        pathIds.isNotEmpty && pathIds.every(positions.containsKey);
    final routePoints = hasValidPath
        ? pathIds.map((id) => positions[id]!).toList()
        : <Offset>[];
    if (routePoints.length > 1) {
      final path = Path()..moveTo(routePoints.first.dx, routePoints.first.dy);
      for (final point in routePoints.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    final destinationIds = destinations
        .map((destination) => destination['node_id'].toString())
        .toSet();
    for (final node in nodes) {
      final id = node['id'];
      if (id is! String || destinationIds.contains(id)) continue;
      final position = positions[id];
      if (position == null) continue;
      canvas.drawCircle(
        position,
        3.5,
        Paint()..color = const Color(0xFF78889A),
      );
      _label(
        canvas,
        node['label'].toString(),
        Offset(position.dx, position.dy + size.height * .045),
        maxWidth: size.width * .19,
        centered: true,
      );
    }

    final selectedNode = routePoints.isNotEmpty ? pathIds.last : null;
    for (final destination in destinations) {
      final nodeId = destination['node_id']?.toString();
      final position = nodeId == null ? null : positions[nodeId];
      if (position == null) continue;

      final cardHeight = (size.height * .18).clamp(34.0, 48.0).toDouble();
      final cardWidth = (size.width * .22).clamp(68.0, 98.0).toDouble();
      var direction = Offset.zero;
      for (final edge in edges) {
        final from = edge['from'];
        final to = edge['to'];
        final neighbourId = from == nodeId
            ? to
            : to == nodeId
            ? from
            : null;
        if (neighbourId is! String) continue;
        final neighbour = positions[neighbourId];
        if (neighbour == null) continue;
        final delta = position - neighbour;
        if (delta.distance > 0) {
          direction = delta / delta.distance;
          break;
        }
      }
      final center = position + direction * (cardHeight / 2 + 5);
      var rect = Rect.fromCenter(
        center: center,
        width: cardWidth,
        height: cardHeight,
      );
      if (rect.left < 3) rect = rect.shift(Offset(3 - rect.left, 0));
      if (rect.right > size.width - 3) {
        rect = rect.shift(Offset(size.width - 3 - rect.right, 0));
      }
      if (rect.top < 3) rect = rect.shift(Offset(0, 3 - rect.top));
      if (rect.bottom > size.height - 3) {
        rect = rect.shift(Offset(0, size.height - 3 - rect.bottom));
      }

      final selected = selectedNode == nodeId;
      final roomRect = RRect.fromRectAndRadius(rect, const Radius.circular(7));
      canvas.drawRRect(
        roomRect,
        Paint()..color = selected ? paleBlue : Colors.white,
      );
      canvas.drawRRect(
        roomRect,
        Paint()
          ..color = selected ? blue : const Color(0xFFD4DDE8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = selected ? 1.8 : 1,
      );
      final label = TextPainter(
        text: TextSpan(
          text: destination['name'].toString(),
          style: TextStyle(
            color: selected ? blue : ink,
            fontSize: 8,
            fontWeight: FontWeight.w700,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        maxLines: 2,
        ellipsis: '…',
      )..layout(maxWidth: rect.width - 8);
      label.paint(
        canvas,
        Offset(
          rect.center.dx - label.width / 2,
          rect.center.dy - label.height / 2,
        ),
      );
    }

    if (routePoints.isNotEmpty) {
      canvas.drawCircle(
        routePoints.first,
        6,
        Paint()..color = const Color(0xFF13A889),
      );
      canvas.drawCircle(
        routePoints.last,
        6,
        Paint()
          ..color = blue
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  void _label(
    Canvas canvas,
    String text,
    Offset position, {
    Color color = muted,
    double maxWidth = 120,
    bool centered = false,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 7.5,
          fontWeight: FontWeight.w800,
          letterSpacing: .3,
        ),
      ),
      textAlign: centered ? TextAlign.center : TextAlign.left,
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: maxWidth);
    painter.paint(
      canvas,
      Offset(
        centered ? position.dx - painter.width / 2 : position.dx,
        position.dy,
      ),
    );
  }

  @override
  bool shouldRepaint(covariant FloorPlanPainter oldDelegate) =>
      oldDelegate.route != route ||
      oldDelegate.nodes != nodes ||
      oldDelegate.edges != edges ||
      oldDelegate.destinations != destinations;
}
