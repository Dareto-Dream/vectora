import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

void main() {
  runApp(const VectorApp());
}

class VectorApp extends StatelessWidget {
  const VectorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: "Canvas",
      theme: ThemeData.dark(),
      home: const CanvasPage(),
    );
  }
}

/* ============================================================
   CAMERA (world <-> screen transform)
   ============================================================ */

class Camera {
  Offset position = const Offset(0, 0); // world space center
  double zoom = 1.0;

  Matrix4 get matrix {
    return Matrix4.identity()
      ..translate(-position.dx, -position.dy)
      ..scale(zoom);
  }

  Offset screenToWorld(Offset screen) {
    return (screen / zoom) + position;
  }

  Offset worldToScreen(Offset world) {
    return (world - position) * zoom;
  }
}

/* ============================================================
   DOCUMENT MODEL
   ============================================================ */

class RectNode {
  Offset pos;
  Size size;
  Color color;

  RectNode(this.pos, this.size, this.color);

  Rect get rect => pos & size;
}

/* ============================================================
   PAGE
   ============================================================ */

class CanvasPage extends StatefulWidget {
  const CanvasPage({super.key});

  @override
  State<CanvasPage> createState() => _CanvasPageState();
}

class _CanvasPageState extends State<CanvasPage> {
  final Camera camera = Camera();

  List<RectNode> nodes = [
    RectNode(const Offset(0, 0), const Size(200, 120), Colors.blue),
    RectNode(const Offset(400, 300), const Size(160, 160), Colors.orange),
  ];

  RectNode? selected;

  Offset? lastPanPoint;
  bool panningCanvas = false;
  bool draggingNode = false;

  /* ================= POINTER HANDLING ================= */

  void onPointerDown(PointerDownEvent e) {
    final world = camera.screenToWorld(e.localPosition);

    // stylus or mouse -> try selecting object
    if (e.kind == PointerDeviceKind.stylus ||
        e.kind == PointerDeviceKind.mouse) {
      for (final node in nodes.reversed) {
        if (node.rect.contains(world)) {
          selected = node;
          draggingNode = true;
          lastPanPoint = world;
          setState(() {});
          return;
        }
      }
    }

    // finger -> pan
    panningCanvas = true;
    lastPanPoint = e.localPosition;
  }

  void onPointerMove(PointerMoveEvent e) {
    if (panningCanvas && lastPanPoint != null) {
      final delta = e.localPosition - lastPanPoint!;
      camera.position -= delta / camera.zoom;
      lastPanPoint = e.localPosition;
      setState(() {});
    }

    if (draggingNode && selected != null && lastPanPoint != null) {
      final world = camera.screenToWorld(e.localPosition);
      final delta = world - lastPanPoint!;
      selected!.pos += delta;
      lastPanPoint = world;
      setState(() {});
    }
  }

  void onPointerUp(PointerUpEvent e) {
    panningCanvas = false;
    draggingNode = false;
    lastPanPoint = null;
  }

  /* ================= PINCH ZOOM ================= */

  double startZoom = 1.0;

  void onScaleStart(ScaleStartDetails d) {
    startZoom = camera.zoom;
  }

  void onScaleUpdate(ScaleUpdateDetails d) {
    // pinch zoom
    camera.zoom = (startZoom * d.scale).clamp(0.2, 6.0);
    setState(() {});
  }

  /* =================================================== */

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Listener(
        onPointerDown: onPointerDown,
        onPointerMove: onPointerMove,
        onPointerUp: onPointerUp,
        child: GestureDetector(
          onScaleStart: onScaleStart,
          onScaleUpdate: onScaleUpdate,
          child: CustomPaint(
            painter: CanvasPainter(camera, nodes, selected),
            size: Size.infinite,
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          nodes.add(
            RectNode(
              camera.position + const Offset(100, 100),
              const Size(180, 100),
              Colors.primaries[math.Random().nextInt(Colors.primaries.length)],
            ),
          );
          setState(() {});
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}

/* ============================================================
   PAINTER
   ============================================================ */

class CanvasPainter extends CustomPainter {
  final Camera camera;
  final List<RectNode> nodes;
  final RectNode? selected;

  CanvasPainter(this.camera, this.nodes, this.selected);

  @override
  void paint(Canvas canvas, Size size) {
    // background
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..color = const Color(0xFF1E1E1E));

    // apply camera transform
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(camera.zoom);
    canvas.translate(-camera.position.dx, -camera.position.dy);

    drawGrid(canvas);
    drawNodes(canvas);

    canvas.restore();
  }

  void drawGrid(Canvas canvas) {
    const grid = 100.0;
    final paint = Paint()
      ..color = Colors.white12
      ..strokeWidth = 1;

    for (int x = -5000; x < 5000; x += grid.toInt()) {
      canvas.drawLine(Offset(x.toDouble(), -5000),
          Offset(x.toDouble(), 5000), paint);
    }

    for (int y = -5000; y < 5000; y += grid.toInt()) {
      canvas.drawLine(Offset(-5000, y.toDouble()),
          Offset(5000, y.toDouble()), paint);
    }
  }

  void drawNodes(Canvas canvas) {
    for (final node in nodes) {
      final paint = Paint()..color = node.color;
      canvas.drawRect(node.rect, paint);

      if (node == selected) {
        final outline = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2 / camera.zoom;

        canvas.drawRect(node.rect, outline);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
