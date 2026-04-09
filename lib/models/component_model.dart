class ComponentModel {
  String id;
  String name;
  String headerInit;
  List<String> checkPoints; // Changed to List
  String footer;

  ComponentModel({
    required this.id,
    required this.name,
    required this.headerInit,
    required this.checkPoints,
    required this.footer,
  });

  factory ComponentModel.fromJson(Map<String, dynamic> json) {
    return ComponentModel(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      headerInit: json['headerInit'] ?? '',
      checkPoints: List<String>.from(json['checkPoints'] ?? []),
      footer: json['footer'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'headerInit': headerInit,
      'checkPoints': checkPoints,
      'footer': footer,
    };
  }
}
