import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'services/service_locator.dart';
import 'tags_screen.dart';
import 'home_screen.dart';
import 'models/project_model.dart';
import 'models/component_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // init
  await ServiceLocator.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: HomeScreen(),
    );
  }
}

class ConnectionsPainter extends CustomPainter {
  final ProjectModel project;

  ConnectionsPainter({required this.project});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.deepPurple.withOpacity(0.5)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    for (var conn in project.connections) {
      try {
        final fromNode = project.nodes.firstWhere((n) => n.id == conn.fromNodeId);
        final toNode = project.nodes.firstWhere((n) => n.id == conn.toNodeId);

        final startX = fromNode.position.x + (conn.fromXPercent * fromNode.size.width * fromNode.scale);
        // Correct for Title Bar height (approx 35.0px) when calculating global Y
        final startY = fromNode.position.y + ((35.0 + (conn.fromYPercent * fromNode.size.height)) * fromNode.scale);
        final endX = toNode.position.x + (conn.toXPercent * toNode.size.width * toNode.scale);
        final endY = toNode.position.y + ((35.0 + (conn.toYPercent * toNode.size.height)) * toNode.scale);

        canvas.drawLine(Offset(startX, startY), Offset(endX, endY), paint);
        
        // Draw round marks at both ends
        final circlePaint = Paint()
          ..color = Colors.deepPurple
          ..style = PaintingStyle.fill;
          
        canvas.drawCircle(Offset(startX, startY), 6, circlePaint);
        canvas.drawCircle(Offset(endX, endY), 6, circlePaint);
      } catch (e) {
        // Node might have been deleted
      }
    }
  }

  @override
  bool shouldRepaint(covariant ConnectionsPainter oldDelegate) => true;
}

class InfiniteCanvasScreen extends StatefulWidget {
  final String projectName;
  const InfiniteCanvasScreen({super.key, required this.projectName});

  @override
  State<InfiniteCanvasScreen> createState() => _InfiniteCanvasScreenState();
}

class _InfiniteCanvasScreenState extends State<InfiniteCanvasScreen> {
  final TransformationController _controller = TransformationController();
  final List<double> _zoomLevels = [0.5, 0.75, 1.0, 1.5, 2.0];
  int _currentZoomIndex = 2;
  int _bottomNavIndex = 1; // Default to 'Connect' (which was index 2, now index 1)
  
  ProjectModel? _projectData;
  final ImagePicker _picker = ImagePicker();
  int? _selectedNodeIndex;
  
  // Connection State
  NodeModel? _connectionSourceNode;
  double? _connectionSourceX;
  double? _connectionSourceY;

  static const double _canvasSize = 5000.0;
  double _baseScale = 1.0;

  @override
  void initState() {
    super.initState();
    _loadProjectData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _centerCanvas();
    });
  }

  void _loadProjectData() {
    final data = ServiceLocator.localStorage.read<Map<String, dynamic>>(widget.projectName);
    if (data != null) {
      setState(() {
        _projectData = ProjectModel.fromJson(data);
      });
    } else {
      _projectData = ProjectModel(projectId: widget.projectName, nodes: []);
    }
  }

  Future<void> _saveState() async {
    if (_projectData != null) {
      await ServiceLocator.localStorage.write(widget.projectName, _projectData!.toJson());
    }
  }

  void _centerCanvas() {
    final size = MediaQuery.of(context).size;
    final double currentScale = _controller.value.getMaxScaleOnAxis();

    _controller.value = Matrix4.identity()
      ..scale(currentScale)
      ..translate(
        -(_canvasSize / 2) + (size.width / 2 / currentScale),
        -(_canvasSize / 2) + (size.height / 2 / currentScale),
      );
  }

  Future<void> _pickImages() async {
    final List<XFile> selectedImages = await _picker.pickMultiImage();
    if (selectedImages.isEmpty) return;

    // Get permanent directory
    final directory = await getApplicationDocumentsDirectory();
print("📂 Data is saved here: ${directory.path}");

    final String projectImagesPath = p.join(directory.path, 'project_images');
    final imagesDir = Directory(projectImagesPath);
    if (!await imagesDir.exists()) {
      await imagesDir.create(recursive: true);
    }

    for (var image in selectedImages) {
      // Copy image to permanent storage
      final String fileName = "img_${DateTime.now().millisecondsSinceEpoch}_${image.name}";
      final String permanentPath = p.join(projectImagesPath, fileName);
      await File(image.path).copy(permanentPath);

      final double stagger = (_projectData?.nodes.length ?? 0) * 20.0;
      final double centerX = _canvasSize / 2;
      final double centerY = _canvasSize / 2;

      _projectData?.nodes.add(NodeModel(
        id: "screen_${DateTime.now().millisecondsSinceEpoch}_${image.name}",
        type: "screen",
        name: image.name,
        imagePath: permanentPath, // Use the NEW permanent path
        position: NodePosition(x: centerX - 180 + stagger, y: centerY - 125 + stagger),
        size: NodeSize(width: 360, height: 250),
      ));
    }

    setState(() {});
    await _saveState();
    _centerCanvas();
  }

  void _showCommentDialogForPage(NodeModel node) {
    final TextEditingController controller = TextEditingController();
    final List<ComponentModel> components = _loadAllComponents();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text("Add Overall Page Comment"),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                components.isNotEmpty 
                ? PopupMenuButton<ComponentModel>(
                    onSelected: (c) {
                      final String checkList = c.checkPoints.map((cp) => "* $cp").join("\n");
                      final String template = "\n//------${c.name} starting---------\n"
                          "Header: ${c.headerInit}\n"
                          "CheckPoints:\n$checkList\n"
                          "Footer: ${c.footer}\n"
                          "//------ends-----------------------------\n";
                      controller.text += template;
                    },
                    itemBuilder: (context) => components.map((c) => PopupMenuItem(
                      value: c,
                      child: Text(c.name),
                    )).toList(),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Pick from Library to Paste"),
                          Icon(Icons.arrow_drop_down, color: Colors.grey.shade600),
                        ],
                      ),
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.all(12),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text("Template Library is empty. Add items in 'Tags' tab.", 
                      style: TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic)),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  maxLines: 8,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: "Enter general feedback for this page...",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  setState(() {
                    node.pageComment = CommentModel(
                      text: controller.text.trim(),
                      xPercent: 0,
                      yPercent: 0, // Page comments stay at 0
                      createdAt: DateTime.now(),
                    );
                  });
                  _saveState();
                }
                Navigator.pop(context);
              },
              child: const Text("Save"),
            ),
          ],
        ),
      ),
    );
  }

  void _showCommentDialog(NodeModel node, double xPercent, double yPercent) {
    final TextEditingController controller = TextEditingController();
    final List<ComponentModel> components = _loadAllComponents();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text("Add Comment"),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.8, // Bigger dialog
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                components.isNotEmpty 
                ? PopupMenuButton<ComponentModel>(
                    onSelected: (c) {
                      final String checkList = c.checkPoints.map((cp) => "* $cp").join("\n");
                      final String template = "\n//------${c.name} starting---------\n"
                          "Header: ${c.headerInit}\n"
                          "CheckPoints:\n$checkList\n"
                          "Footer: ${c.footer}\n"
                          "//------ends-----------------------------\n";
                      controller.text += template;
                    },
                    itemBuilder: (context) => components.map((c) => PopupMenuItem(
                      value: c,
                      child: Text(c.name),
                    )).toList(),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Pick from Library to Paste"),
                          Icon(Icons.arrow_drop_down, color: Colors.grey.shade600),
                        ],
                      ),
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.all(12),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text("Template Library is empty. Add items in 'Tags' tab.", 
                      style: TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic)),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  maxLines: 8,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: "Enter your comment here...",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  setState(() {
                    node.comments.add(CommentModel(
                      text: controller.text.trim(),
                      xPercent: xPercent,
                      yPercent: yPercent,
                      createdAt: DateTime.now(),
                    ));
                  });
                  _saveState();
                }
                Navigator.pop(context);
              },
              child: const Text("Save"),
            ),
          ],
        ),
      ),
    );
  }

  List<ComponentModel> _loadAllComponents() {
    final dynamic savedData = ServiceLocator.localStorage.read('components');
    if (savedData != null && savedData is List) {
      return savedData.map((e) => ComponentModel.fromJson(Map<String, dynamic>.from(e))).toList();
    }
    return [];
  }

  void _showEditNodeNameDialog(NodeModel node) {
    final TextEditingController controller = TextEditingController(text: node.name);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Edit Image Name"),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: "Enter image name...",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                setState(() {
                  node.name = controller.text.trim();
                });
                _saveState();
              }
              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _showEditCommentDialog(NodeModel? node, ConnectionModel? connection, CommentModel comment, {bool isPageComment = false}) {
    final TextEditingController controller = TextEditingController(text: comment.text);
    final List<ComponentModel> components = _loadAllComponents();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(isPageComment ? "Edit Page Comment" : "Edit Comment"),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                components.isNotEmpty 
                ? PopupMenuButton<ComponentModel>(
                    onSelected: (c) {
                      final String checkList = c.checkPoints.map((cp) => "* $cp").join("\n");
                      final String template = "\n//------${c.name} starting---------\n"
                          "Header: ${c.headerInit}\n"
                          "CheckPoints:\n$checkList\n"
                          "Footer: ${c.footer}\n"
                          "//------ends-----------------------------\n";
                      controller.text += template;
                    },
                    itemBuilder: (context) => components.map((c) => PopupMenuItem(
                      value: c,
                      child: Text(c.name),
                    )).toList(),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Pick from Library to Paste"),
                          Icon(Icons.arrow_drop_down, color: Colors.grey.shade600),
                        ],
                      ),
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.all(12),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text("Template Library is empty. Add items in 'Tags' tab.", 
                      style: TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic)),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  maxLines: 8,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: "Update your comment...",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  setState(() {
                    comment.text = controller.text.trim();
                  });
                  _saveState();
                }
                Navigator.pop(context);
              },
              child: const Text("Save"),
            ),
          ],
        ),
      ),
    );
  }

  void _showViewCommentDialog(NodeModel? node, ConnectionModel? connection, CommentModel comment, {bool isPageComment = false}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(isPageComment ? "Page Comment" : "Comment Details"),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.edit, color: Colors.blue),
                  onPressed: () {
                    Navigator.pop(context);
                    _showEditCommentDialog(node, connection, comment, isPageComment: isPageComment);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: () {
                    setState(() {
                      if (isPageComment && node != null) {
                        node.pageComment = null;
                      } else if (node != null) {
                        node.comments.remove(comment);
                      } else if (connection != null) {
                        connection.comment = null;
                      }
                    });
                    _saveState();
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
          ],
        ),
        content: Text(comment.text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Close"),
          ),
        ],
      ),
    );
  }

  void _showConnectionCommentDialog(ConnectionModel connection) {
    if (connection.comment != null) {
      _showViewCommentDialog(null, connection, connection.comment!);
      return;
    }

    final TextEditingController controller = TextEditingController();
    final List<ComponentModel> components = _loadAllComponents();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text("Add Connection Comment"),
          content: SizedBox(
            width: MediaQuery.of(context).size.width * 0.8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                components.isNotEmpty 
                ? PopupMenuButton<ComponentModel>(
                    onSelected: (c) {
                      final String checkList = c.checkPoints.map((cp) => "* $cp").join("\n");
                      final String template = "\n//------${c.name} starting---------\n"
                          "Header: ${c.headerInit}\n"
                          "CheckPoints:\n$checkList\n"
                          "Footer: ${c.footer}\n"
                          "//------ends-----------------------------\n";
                      controller.text += template;
                    },
                    itemBuilder: (context) => components.map((c) => PopupMenuItem(
                      value: c,
                      child: Text(c.name),
                    )).toList(),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey.shade400),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text("Pick from Library to Paste"),
                          Icon(Icons.arrow_drop_down, color: Colors.grey.shade600),
                        ],
                      ),
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.all(12),
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Text("Template Library is empty.", 
                      style: TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic)),
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: controller,
                  maxLines: 8,
                  autofocus: true,
                  decoration: const InputDecoration(
                    hintText: "Enter your comment here...",
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  setState(() {
                    connection.comment = CommentModel(
                      text: controller.text.trim(),
                      xPercent: 0,
                      yPercent: 0,
                      createdAt: DateTime.now(),
                    );
                  });
                  _saveState();
                }
                Navigator.pop(context);
              },
              child: const Text("Save"),
            ),
          ],
        ),
      ),
    );
  }

  void _setZoom(int index) {
    if (index < 0 || index >= _zoomLevels.length) return;
    setState(() {
      _currentZoomIndex = index;
      double newScale = _zoomLevels[_currentZoomIndex];
      Matrix4 newMatrix = _controller.value.clone();
      newMatrix[0] = newScale;
      newMatrix[5] = newScale;
      newMatrix[10] = newScale;
      _controller.value = newMatrix;
    });
  }

  Widget _buildNodeContent(NodeModel node) {
    Widget coreContent;
    if (node.type == "screen" && node.imagePath != null) {
      coreContent = Image.file(
        File(node.imagePath!),
        width: node.size.width,
        height: node.size.height, // Enforce fixed height for accurate math
        fit: BoxFit.cover, // Fill the box
        errorBuilder: (context, error, stackTrace) => const AspectRatio(
          aspectRatio: 1,
          child: Center(child: Icon(Icons.broken_image, color: Colors.red)),
        ),
      );
    } else if (node.type == "decision") {
      coreContent = AspectRatio(
        aspectRatio: 1,
        child: Center(
          child: Text(
            node.name,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
          ),
        ),
      );
    } else {
      coreContent = SizedBox(width: node.size.width, height: node.size.height);
    }

    return GestureDetector(
      onTapUp: (details) {
        if (_bottomNavIndex == 1) { // Connect Mode
          final double xPercent = details.localPosition.dx / node.size.width;
          final double yPercent = details.localPosition.dy / node.size.height; // Fixed: use dynamic height

          if (_connectionSourceNode == null) {
            setState(() {
              _connectionSourceNode = node;
              _connectionSourceX = xPercent;
              _connectionSourceY = yPercent;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text("Select target node to connect"), duration: Duration(seconds: 1)),
            );
          } else {
            setState(() {
              _projectData?.connections.add(ConnectionModel(
                id: "conn_${DateTime.now().millisecondsSinceEpoch}",
                fromNodeId: _connectionSourceNode!.id,
                fromXPercent: _connectionSourceX!,
                fromYPercent: _connectionSourceY!,
                toNodeId: node.id,
                toXPercent: xPercent,
                toYPercent: yPercent,
              ));
              _connectionSourceNode = null;
              _connectionSourceX = null;
              _connectionSourceY = null;
            });
            _saveState();
          }
        } else if (_bottomNavIndex == 2) { // Comment Mode
          final double xPercent = details.localPosition.dx / node.size.width;
          final double yPercent = details.localPosition.dy / 250;
          _showCommentDialog(node, xPercent, yPercent);
        }
      },
      child: Stack(
        children: [
          coreContent,
          // Render existing comments
          ...node.comments.map((comment) {
            return Positioned(
              left: comment.xPercent * node.size.width - 12,
              top: comment.yPercent * node.size.height - 12, // Fixed
              child: GestureDetector(
                onTap: () {
                  _showViewCommentDialog(node, null, comment);
                },
                child: Tooltip(
                  message: comment.text,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.deepPurple,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.chat_bubble_rounded,
                      size: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100, // Infinity background look
      appBar: AppBar(
        title: Text(widget.projectName), // Display current project name
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.center_focus_strong),
            tooltip: "Reset View",
            onPressed: _centerCanvas,
          ),
          IconButton(
            icon: const Icon(Icons.remove),
            onPressed: _currentZoomIndex > 0 ? () => _setZoom(_currentZoomIndex - 1) : null,
          ),
          Center(
            child: SizedBox(
              width: 40,
              child: Text(
                "${_zoomLevels[_currentZoomIndex]}x",
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: _currentZoomIndex < _zoomLevels.length - 1
                ? () => _setZoom(_currentZoomIndex + 1)
                : null,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return InteractiveViewer(
            transformationController: _controller,
            // scaleEnabled: true, // 👈 Enable pinch-to-zoom for background canvas
            minScale: 0.1,
            maxScale: 5.0,
            constrained: false, // 👈 KEY: Allow child to be bigger than viewport without centering/clamping
            boundaryMargin: const EdgeInsets.all(5000),
            child: SizedBox(
              width: _canvasSize,
              height: _canvasSize,
              child: Stack(
                children: [
                   if (_projectData == null || _projectData!.nodes.isEmpty)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(40.0),
                        child: Text(
                          "No nodes yet.\nTap 'Upload' or use tools.",
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey, fontSize: 16),
                        ),
                      ),
                    )
                  else
                    ..._projectData!.nodes.asMap().entries.map((entry) {
                      final int index = entry.key;
                      final NodeModel node = entry.value;
                      final bool isSelected = _selectedNodeIndex == index;

                      return Positioned(
                        left: node.position.x,
                        top: node.position.y,
                        child: GestureDetector(
                          onTap: _bottomNavIndex == 3 // Select Mode
                              ? () => setState(() => _selectedNodeIndex = index)
                              : null,
                          onScaleStart: _bottomNavIndex == 3
                              ? (details) {
                                  setState(() => _selectedNodeIndex = index);
                                  _baseScale = node.scale;
                                }
                              : null,
                          onScaleUpdate: _bottomNavIndex == 3
                              ? (details) {
                                  setState(() {
                                    if (details.pointerCount >= 2) {
                                      node.scale = (_baseScale * details.scale).clamp(0.1, 10.0);
                                    }
                                    double currentCanvasScale = _controller.value.getMaxScaleOnAxis();
                                    node.position.x += details.focalPointDelta.dx / currentCanvasScale;
                                    node.position.y += details.focalPointDelta.dy / currentCanvasScale;
                                  });
                                  _saveState(); // Real-time save
                                }
                              : null,
                          child: Transform.scale(
                            scale: node.scale,
                            alignment: Alignment.topLeft, // Fixed: align scale to top-left for easier math
                            child: SizedBox(
                              width: node.size.width,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Title bar OUTSIDE the image - FIXED HEIGHT
                                  SizedBox(
                                    height: 35,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Expanded(
                                          child: GestureDetector(
                                            onTap: () => _showEditNodeNameDialog(node),
                                            child: Text(
                                              node.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Colors.deepPurple,
                                                decoration: TextDecoration.underline,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ),
                                        // Multi-purpose Page Comment Button
                                        GestureDetector(
                                          onTap: () {
                                            if (node.pageComment == null) {
                                              _showCommentDialogForPage(node);
                                            } else {
                                              _showViewCommentDialog(node, null, node.pageComment!, isPageComment: true);
                                            }
                                          },
                                          child: Icon(
                                            node.pageComment == null 
                                              ? Icons.add_comment_rounded 
                                              : Icons.chat_bubble_rounded,
                                            size: 20,
                                            color: node.pageComment == null 
                                              ? Colors.deepPurple.withOpacity(0.5) 
                                              : Colors.deepPurple,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),),
                                  Container(
                                    width: node.size.width,
                                    decoration: BoxDecoration(
                                      color: node.type == "screen" ? Colors.transparent : Colors.amber.shade100,
                                      borderRadius: node.type == "decision" ? BorderRadius.circular(node.size.width / 2) : null,
                                      border: isSelected
                                          ? Border.all(color: Colors.deepPurple, width: 3)
                                          : (_bottomNavIndex == 3 // Select Mode
                                          ? Border.all(
                                          color: Colors.deepPurple.withOpacity(0.3),
                                          width: 1)
                                          : null),
                                      boxShadow: isSelected
                                          ? [BoxShadow(
                                          color: Colors.deepPurple.withOpacity(0.2),
                                          blurRadius: 10,
                                          spreadRadius: 2)]
                                          : null,
                                    ),
                                    child: _buildNodeContent(node),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    
                    // Render connection lines in front
                    if (_projectData != null && _projectData!.connections.isNotEmpty)
                      Positioned.fill(
                        child: IgnorePointer( // Don't block image taps
                          child: CustomPaint(
                            painter: ConnectionsPainter(project: _projectData!),
                          ),
                        ),
                      ),
                    
                    if (_projectData != null)
                      ..._projectData!.connections.map((conn) {
                        try {
                          final fromNode = _projectData!.nodes.firstWhere((n) => n.id == conn.fromNodeId);
                          final toNode = _projectData!.nodes.firstWhere((n) => n.id == conn.toNodeId);
                          
                          final startX = fromNode.position.x + (conn.fromXPercent * fromNode.size.width * fromNode.scale);
                          final startY = fromNode.position.y + ((35.0 + (conn.fromYPercent * fromNode.size.height)) * fromNode.scale);
                          final endX = toNode.position.x + (conn.toXPercent * toNode.size.width * toNode.scale);
                          final endY = toNode.position.y + ((35.0 + (conn.toYPercent * toNode.size.height)) * toNode.scale);
                          
                          final midX = (startX + endX) / 2;
                          final midY = (startY + endY) / 2;

                          return Stack(
                            children: [
                              // Midpoint Comment Button
                              Positioned(
                                left: midX - 15,
                                top: midY - 15,
                                child: GestureDetector(
                                  onTap: () => _showConnectionCommentDialog(conn),
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: conn.comment == null ? Colors.white : Colors.deepPurple,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.deepPurple, width: 2),
                                      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                                    ),
                                    child: Icon(
                                      conn.comment == null ? Icons.add_comment : Icons.chat_bubble,
                                      size: 16,
                                      color: conn.comment == null ? Colors.deepPurple : Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                              // Delete handle
                              Positioned(
                                left: midX + 10,
                                top: midY - 25,
                                child: GestureDetector(
                                  onTap: () async {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text("Delete Connection?"),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
                                          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text("Delete")),
                                        ],
                                      ),
                                    );
                                    if (confirm == true) {
                                      setState(() => _projectData!.connections.remove(conn));
                                      _saveState();
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                                    child: const Icon(Icons.close, size: 12, color: Colors.white),
                                  ),
                                ),
                              ),
                            ],
                          );
                        } catch (e) {
                          return const SizedBox.shrink();
                        }
                      }),
                      
                ],
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _bottomNavIndex,
        onTap: (index) {
          if (index == 0) {
            _pickImages();
          } else {
            setState(() {
              if (_bottomNavIndex == index && index == 3) {
                // Toggle Select mode off (Select is now index 3)
                _bottomNavIndex = 1; // Switch to neutral mode
                _selectedNodeIndex = null;
              } else {
                _bottomNavIndex = index;
                if (index != 3) _selectedNodeIndex = null;
              }
            });
          }
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: Colors.deepPurple,
        unselectedItemColor: Colors.grey.shade500,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
        elevation: 16,
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.add_photo_alternate_outlined), label: 'Upload'),
          BottomNavigationBarItem(
              icon: Icon(Icons.account_tree_outlined), label: 'Connect'),
          BottomNavigationBarItem(
              icon: Icon(Icons.chat_bubble_outline_rounded), label: 'Comment'),
          BottomNavigationBarItem(
              icon: Icon(Icons.open_with_rounded), label: 'Select'),
        ],
      ),
    );
  }
}