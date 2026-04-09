import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'services/service_locator.dart';
import 'models/project_model.dart';
import 'main.dart';
import 'tags_screen.dart'; // This is now ComponentsScreen
import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<String> _projects = [];
  final String _storageKey = 'projects';
  int _currentIndex = 0; // 0 for Projects, 1 for Components
  int _importNonce = 0; // Increment this to force refresh of tabs on import

  @override
  void initState() {
    super.initState();
    _loadProjects();
  }

  void _loadProjects() {
    final savedProjects = ServiceLocator.localStorage.read<List<dynamic>>(_storageKey);
    if (savedProjects != null) {
      setState(() {
        _projects = savedProjects.cast<String>();
      });
    }
  }

  Future<void> _saveProject(String name) async {
    final updatedProjects = List<String>.from(_projects)..add(name);
    await ServiceLocator.localStorage.write(_storageKey, updatedProjects);
    
    // Initialize empty project data
    final newProject = ProjectModel(projectId: name, nodes: []);
    await ServiceLocator.localStorage.write(name, newProject.toJson());

    setState(() {
      _projects = updatedProjects;
    });
  }

  Future<void> _deleteProject(int index) async {
    final updatedProjects = List<String>.from(_projects)..removeAt(index);
    await ServiceLocator.localStorage.write(_storageKey, updatedProjects);
    setState(() {
      _projects = updatedProjects;
    });
  }

  void _showCreateProjectDialog() {
    final TextEditingController controller = TextEditingController();
    String? errorText;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("New Project"),
              content: TextField(
                controller: controller,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: "Project Name",
                  hintText: "Enter unique name",
                  errorText: errorText,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (errorText != null) {
                    setDialogState(() => errorText = null);
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Cancel"),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final name = controller.text.trim();
                    if (name.isEmpty) {
                      setDialogState(() => errorText = "Name cannot be empty");
                      return;
                    }
                    if (_projects.contains(name)) {
                      setDialogState(() => errorText = "Project already exists");
                      return;
                    }

                    await _saveProject(name);
                    if (mounted) {
                      Navigator.pop(context); // Close dialog
                      _navigateToProject(name);
                    }
                  },
                  child: const Text("Create"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _navigateToProject(String projectName) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => InfiniteCanvasScreen(projectName: projectName),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: Text(_currentIndex == 0 ? "Floweristic Projects" : "System Components", 
            style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.deepPurple,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.download_rounded),
            tooltip: "Import All Data",
            onPressed: _importAllData,
          ),
          IconButton(
            icon: const Icon(Icons.upload_rounded),
            tooltip: "Export All Data",
            onPressed: _exportAllData,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _currentIndex == 0 
          ? (_projects.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.folder_open_rounded, size: 80, color: Colors.grey.shade300),
                      const SizedBox(height: 16),
                      Text(
                        "No projects yet.\nTap + to create your first design.",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey.shade500, fontSize: 16),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _projects.length,
                  itemBuilder: (context, index) {
                    final project = _projects[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      elevation: 2,
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        leading: const CircleAvatar(
                          backgroundColor: Colors.deepPurple,
                          child: Icon(Icons.palette_outlined, color: Colors.white),
                        ),
                        title: Text(project, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        subtitle: Text("Project #${index + 1}", style: TextStyle(color: Colors.grey.shade600)),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          onPressed: () => _confirmDelete(index),
                        ),
                        onTap: () => _navigateToProject(project),
                      ),
                    );
                  },
                ))
          : ComponentsScreen(key: ValueKey('comp_$_importNonce')),
      floatingActionButton: _currentIndex == 0 
          ? FloatingActionButton.extended(
              onPressed: _showCreateProjectDialog,
              backgroundColor: Colors.deepPurple,
              icon: const Icon(Icons.add),
              label: const Text("New Project"),
            )
          : null, // ComponentsScreen has its own FAB
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        selectedItemColor: Colors.deepPurple,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.grid_view_rounded), label: "Projects"),
          BottomNavigationBarItem(icon: Icon(Icons.category_rounded), label: "Components"),
        ],
      ),
    );
  }

  void _confirmDelete(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Project?"),
        content: Text("Are you sure you want to delete '${_projects[index]}'? This action cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteProject(index);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Future<void> _exportAllData() async {
    try {
      final Map<String, dynamic> exportBundle = {
        'projects_list': _projects,
        'projects_data': {},
        'components': ServiceLocator.localStorage.read('components') ?? [],
      };

      final Map<String, String> imageData = {};
      
      for (var projectName in _projects) {
        final projectJson = ServiceLocator.localStorage.read(projectName);
        if (projectJson != null) {
          final project = ProjectModel.fromJson(Map<String, dynamic>.from(projectJson));
          exportBundle['projects_data'][projectName] = projectJson;
          
          // Encode images to Base64
          for (var node in project.nodes) {
            if (node.imagePath != null) {
              final file = File(node.imagePath!);
              if (await file.exists()) {
                final String fileName = p.basename(node.imagePath!);
                final List<int> imageBytes = await file.readAsBytes();
                imageData[fileName] = base64Encode(imageBytes);
              }
            }
          }
        }
      }
      exportBundle['images'] = imageData;

      final String jsonString = jsonEncode(exportBundle);
      final Uint8List bytes = Uint8List.fromList(utf8.encode(jsonString));
      
      // Open Save File dialog
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Backup',
        fileName: 'floweristic_backup_${DateTime.now().millisecondsSinceEpoch}.json',
        type: FileType.custom,
        allowedExtensions: ['json'],
        bytes: bytes, // Required for Android/iOS
      );

      if (outputPath == null) return; // User cancelled

      // On Desktop, we still need to write the file manually if only the path was returned
      if (!Platform.isAndroid && !Platform.isIOS) {
        final file = File(outputPath);
        await file.writeAsString(jsonString);
      }
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Data saved to: $outputPath")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Export failed: $e")),
        );
      }
    }
  }

  Future<void> _importAllData() async {
    try {
      // Open native file browser
      final FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      if (result == null || result.files.single.path == null) return;

      final File file = File(result.files.single.path!);
      final String jsonString = await file.readAsString();
      final Map<String, dynamic> importedData = jsonDecode(jsonString);

      // Validation
      if (!importedData.containsKey('projects_list') || !importedData.containsKey('components')) {
        throw "Invalid backup file format";
      }

      // Restore Projects List
      final List<dynamic> projectsList = importedData['projects_list'];
      await ServiceLocator.localStorage.write(_storageKey, projectsList);
      
      final Map<String, dynamic> projectsData = Map<String, dynamic>.from(importedData['projects_data'] ?? {});

      // Restore Images
      final Map<String, dynamic> imageData = importedData['images'] ?? {};
      final Directory appDocDir = await getApplicationDocumentsDirectory();
      
      for (var entry in imageData.entries) {
        final String fileName = entry.key;
        final String base64Content = entry.value;
        final Uint8List bytes = base64Decode(base64Content);
        
        // Save to project-specific or flat directory (here we use flat for backup restore)
        final String localPath = p.join(appDocDir.path, 'restored_images', fileName);
        final File file = File(localPath);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(bytes);
        
        // Update paths in project data
        for (var projectKey in projectsData.keys) {
            final Map<String, dynamic> projectMap = Map<String, dynamic>.from(projectsData[projectKey]);
            final List<dynamic> nodes = List<dynamic>.from(projectMap['nodes'] ?? []);
            for (var node in nodes) {
                if (node['imagePath'] != null && p.basename(node['imagePath']) == fileName) {
                    node['imagePath'] = localPath;
                }
            }
            projectsData[projectKey] = projectMap;
        }
      }

      // Save updated project data
      for (var entry in projectsData.entries) {
        await ServiceLocator.localStorage.write(entry.key, entry.value);
      }

      // Restore Components
      final List<dynamic> components = importedData['components'] ?? [];
      await ServiceLocator.localStorage.write('components', components);

      if (mounted) {
        setState(() {
          _projects = List<String>.from(projectsList);
          _importNonce++; // Forces the ComponentsScreen to re-init
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("All data (Projects & Components) restored!")),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Import failed: $e")),
        );
      }
    }
  }
}
