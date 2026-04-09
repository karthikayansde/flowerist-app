import 'local_storage_service.dart';

class ServiceLocator{

  // local storage init start ----------
  static ILocalStorage? _localStorage;
  static ILocalStorage get localStorage => _localStorage!;
  static Future<void> initLocalStorage() async {
    if (_localStorage != null) return;
    _localStorage = LocalStorageService();
    await _localStorage!.init();
  }
  static Future<void> init() async {
    await initLocalStorage();
  }

}

// usage
// Future<void> main() async {
//   WidgetsFlutterBinding.ensureInitialized();
//   // init
//   await ServiceLocator.init();
//   // secure storage
//   await ServiceLocator.secureStorage.write('name', 'karthik');
//   print(await ServiceLocator.secureStorage.read('name'));
//   // storage.delete('name');
//   await ServiceLocator.secureStorage.deleteAll();
//   print(await ServiceLocator.secureStorage.read('name'));
//   // local storage
//   await ServiceLocator.localStorage.write('name', 'karthik');
//   print(ServiceLocator.localStorage.read('name'));
//   // storage.delete('name');
//   await ServiceLocator.localStorage.deleteAll();
//   print(ServiceLocator.localStorage.read('name'));
// }