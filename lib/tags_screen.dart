import 'package:flutter/material.dart';
import 'services/service_locator.dart';
import 'models/component_model.dart';

class ComponentsScreen extends StatefulWidget {
  const ComponentsScreen({super.key});

  @override
  State<ComponentsScreen> createState() => _ComponentsScreenState();
}

class _ComponentsScreenState extends State<ComponentsScreen> {
  List<ComponentModel> _components = [];
  final String _storageKey = 'components';

  @override
  void initState() {
    super.initState();
    _loadComponents();
  }

  void _loadComponents() {
    final savedData = ServiceLocator.localStorage.read<List<dynamic>>(_storageKey);
    if (savedData != null) {
      setState(() {
        _components = savedData.map((e) => ComponentModel.fromJson(e)).toList();
      });
    }
  }

  Future<void> _saveComponents() async {
    await ServiceLocator.localStorage.write(_storageKey, _components.map((e) => e.toJson()).toList());
  }

  void _showComponentDialog({ComponentModel? component}) {
    final nameController = TextEditingController(text: component?.name);
    final headerController = TextEditingController(text: component?.headerInit);
    final footerController = TextEditingController(text: component?.footer);
    final List<String> tempCheckpoints = List.from(component?.checkPoints ?? []);
    final checkpointEntryController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(component == null ? "New Component" : "Edit Component"),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: "Component Name", border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: headerController,
                  decoration: const InputDecoration(labelText: "Header / Init", border: OutlineInputBorder()),
                  maxLines: 2,
                ),
                const SizedBox(height: 12),
                const Text("Check Points:", style: TextStyle(fontWeight: FontWeight.bold)),
                ...tempCheckpoints.asMap().entries.map((entry) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(child: Text("• ${entry.value}")),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 20),
                        onPressed: () => setDialogState(() => tempCheckpoints.removeAt(entry.key)),
                      ),
                    ],
                  ),
                )),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: checkpointEntryController,
                        decoration: const InputDecoration(hintText: "New checkpoint..."),
                        onSubmitted: (_) {
                          if (checkpointEntryController.text.isNotEmpty) {
                            setDialogState(() {
                              tempCheckpoints.add(checkpointEntryController.text);
                              checkpointEntryController.clear();
                            });
                          }
                        },
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle, color: Colors.deepPurple),
                      onPressed: () {
                        if (checkpointEntryController.text.isNotEmpty) {
                          setDialogState(() {
                            tempCheckpoints.add(checkpointEntryController.text);
                            checkpointEntryController.clear();
                          });
                        }
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: footerController,
                  decoration: const InputDecoration(labelText: "Footer", border: OutlineInputBorder()),
                  maxLines: 2,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.isNotEmpty) {
                  setState(() {
                    if (component == null) {
                      _components.add(ComponentModel(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        name: nameController.text,
                        headerInit: headerController.text,
                        checkPoints: tempCheckpoints,
                        footer: footerController.text,
                      ));
                    } else {
                      component.name = nameController.text;
                      component.headerInit = headerController.text;
                      component.checkPoints = tempCheckpoints;
                      component.footer = footerController.text;
                    }
                  });
                  _saveComponents();
                  Navigator.pop(context);
                }
              },
              child: const Text("Save"),
            ),
          ],
        ),
      ),
    );
  }

  void _showComponentDetails(ComponentModel component) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Text(component.name, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.deepPurple)),
              const Divider(height: 32),
              
              _buildDetailSection("Header / Init", component.headerInit),
              const SizedBox(height: 24),
              
              const Text("Check Points", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
              const SizedBox(height: 8),
              if (component.checkPoints.isEmpty) 
                const Text("No checkpoints added.")
              else 
                ...component.checkPoints.map((cp) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text("• ", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.deepPurple)),
                      Expanded(child: Text(cp, style: const TextStyle(fontSize: 16))),
                    ],
                  ),
                )),
              
              const SizedBox(height: 24),
              _buildDetailSection("Footer", component.footer),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailSection(String title, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey)),
        const SizedBox(height: 8),
        Text(content.isNotEmpty ? content : "Not specified", style: const TextStyle(fontSize: 16)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Components"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.deepPurple,
        elevation: 0,
      ),
      body: _components.isEmpty
          ? const Center(child: Text("No components yet. Add one!"))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _components.length,
              itemBuilder: (context, index) {
                final comp = _components[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    title: Text(comp.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text("${comp.checkPoints.length} Checkpoints", maxLines: 1),
                    onTap: () => _showComponentDetails(comp),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _showComponentDialog(component: comp)),
                        IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () {
                              setState(() => _components.removeAt(index));
                              _saveComponents();
                            }),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showComponentDialog(),
        backgroundColor: Colors.deepPurple,
        child: const Icon(Icons.add),
      ),
    );
  }
}
