class ProjectModel {
  String projectId;
  List<NodeModel> nodes;
  List<ConnectionModel> connections;

  ProjectModel({
    required this.projectId,
    required this.nodes,
    this.connections = const [],
  });

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    return ProjectModel(
      projectId: json['projectId'] ?? '',
      nodes: (json['nodes'] as List? ?? [])
          .map((e) => NodeModel.fromJson(e))
          .toList(),
      connections: (json['connections'] as List? ?? [])
          .map((e) => ConnectionModel.fromJson(e))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'projectId': projectId,
      'nodes': nodes.map((e) => e.toJson()).toList(),
      'connections': connections.map((e) => e.toJson()).toList(),
    };
  }
}

class NodeModel {
  String id;
  String type;
  String name;
  String? imagePath;
  NodePosition position;
  NodeSize size;
  List<CommentModel> comments;
  CommentModel? pageComment; // New field for overall page comment
  List<dynamic> hotspots;
  List<dynamic>? connections;
  double scale;

  NodeModel({
    required this.id,
    required this.type,
    required this.name,
    this.imagePath,
    required this.position,
    required this.size,
    this.comments = const [],
    this.pageComment,
    this.hotspots = const [],
    this.connections,
    this.scale = 1.0,
  });

  factory NodeModel.fromJson(Map<String, dynamic> json) {
    return NodeModel(
      id: json['id'] ?? '',
      type: json['type'] ?? 'screen',
      name: json['name'] ?? '',
      imagePath: json['imagePath'],
      position: NodePosition.fromJson(json['position'] ?? {'x': 0.0, 'y': 0.0}),
      size: NodeSize.fromJson(json['size'] ?? {'width': 360.0, 'height': 250.0}),
      comments: (json['comments'] as List? ?? [])
          .map((e) => CommentModel.fromJson(e))
          .toList(),
      pageComment: json['pageComment'] != null 
          ? CommentModel.fromJson(json['pageComment']) 
          : null,
      hotspots: json['hotspots'] ?? [],
      connections: json['connections'],
      scale: (json['scale'] ?? 1.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'type': type,
      'name': name,
      'imagePath': imagePath,
      'position': position.toJson(),
      'size': size.toJson(),
      'comments': comments.map((e) => e.toJson()).toList(),
      'pageComment': pageComment?.toJson(),
      'hotspots': hotspots,
      'connections': connections,
      'scale': scale,
    };
  }
}

class CommentModel {
  String text;
  double xPercent;
  double yPercent;
  DateTime createdAt;

  CommentModel({
    required this.text,
    required this.xPercent,
    required this.yPercent,
    required this.createdAt,
  });

  factory CommentModel.fromJson(Map<String, dynamic> json) {
    return CommentModel(
      text: json['text'] ?? '',
      xPercent: (json['xPercent'] ?? 0.0).toDouble(),
      yPercent: (json['yPercent'] ?? 0.0).toDouble(),
      createdAt: DateTime.parse(json['createdAt'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() => {
    'text': text,
    'xPercent': xPercent,
    'yPercent': yPercent,
    'createdAt': createdAt.toIso8601String(),
  };
}

class ConnectionModel {
  String id;
  String fromNodeId;
  double fromXPercent;
  double fromYPercent;
  String toNodeId;
  double toXPercent;
  double toYPercent;
  CommentModel? comment;

  ConnectionModel({
    required this.id,
    required this.fromNodeId,
    required this.fromXPercent,
    required this.fromYPercent,
    required this.toNodeId,
    required this.toXPercent,
    required this.toYPercent,
    this.comment,
  });

  factory ConnectionModel.fromJson(Map<String, dynamic> json) {
    return ConnectionModel(
      id: json['id'] ?? '',
      fromNodeId: json['fromNodeId'] ?? '',
      fromXPercent: (json['fromXPercent'] ?? 0.0).toDouble(),
      fromYPercent: (json['fromYPercent'] ?? 0.0).toDouble(),
      toNodeId: json['toNodeId'] ?? '',
      toXPercent: (json['toXPercent'] ?? 0.0).toDouble(),
      toYPercent: (json['toYPercent'] ?? 0.0).toDouble(),
      comment: json['comment'] != null ? CommentModel.fromJson(json['comment']) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'fromNodeId': fromNodeId,
    'fromXPercent': fromXPercent,
    'fromYPercent': fromYPercent,
    'toNodeId': toNodeId,
    'toXPercent': toXPercent,
    'toYPercent': toYPercent,
    'comment': comment?.toJson(),
  };
}

class NodePosition {
  double x;
  double y;

  NodePosition({required this.x, required this.y});

  factory NodePosition.fromJson(Map<String, dynamic> json) {
    return NodePosition(
      x: (json['x'] ?? 0.0).toDouble(),
      y: (json['y'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {'x': x, 'y': y};
}

class NodeSize {
  double width;
  double height;

  NodeSize({required this.width, required this.height});

  factory NodeSize.fromJson(Map<String, dynamic> json) {
    return NodeSize(
      width: (json['width'] ?? 0.0).toDouble(),
      height: (json['height'] ?? 0.0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {'width': width, 'height': height};
}
