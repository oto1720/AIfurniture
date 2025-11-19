import 'dart:io';
import 'dart:convert';

Future<void> main() async {
  // Load .env manually since we are in a script
  final envFile = File('.env');
  if (!envFile.existsSync()) {
    print('.env file not found');
    return;
  }
  
  final lines = await envFile.readAsLines();
  String? apiKey;
  for (var line in lines) {
    if (line.trim().startsWith('GEMINI_API_KEY')) {
      final parts = line.split('=');
      if (parts.length >= 2) {
        apiKey = parts.sublist(1).join('=').trim();
        // Remove quotes if present
        if ((apiKey.startsWith('"') && apiKey.endsWith('"')) || 
            (apiKey.startsWith("'") && apiKey.endsWith("'"))) {
          apiKey = apiKey.substring(1, apiKey.length - 1);
        }
      }
      break;
    }
  }

  if (apiKey == null || apiKey.isEmpty) {
    print('GEMINI_API_KEY not found or empty in .env');
    print('File content preview:');
    for (var line in lines) {
      print(line.replaceAll(RegExp(r'=.+'), '=***'));
    }
    return;
  }

  print('Using API Key: ${apiKey.substring(0, 5)}...');

  try {
    // There isn't a direct static method to list models in the Dart SDK easily accessible 
    // without initializing a model, but we can try to use the REST API via http 
    // or just try a known working model 'gemini-pro' to see if it connects at all.
    // However, the SDK *does* have listModels if we look at the source, but maybe not exposed in the high level.
    // Let's try to use a raw HTTP request to list models which is reliable.
    
    // We will use a raw HTTP request to list models.
    // GET https://generativelanguage.googleapis.com/v1beta/models?key=API_KEY
    
    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models?key=$apiKey');
    final request = await HttpClient().getUrl(uri);
    final response = await request.close();
    
    if (response.statusCode == 200) {
      final responseBody = await response.transform(SystemEncoding().decoder).join();
      final json = jsonDecode(responseBody);
      final models = json['models'] as List;
      print('Found ${models.length} models.');
      print('Gemini Models:');
      for (var model in models) {
        print(model['name']);
      }
    } else {
      print('Failed to list models. Status code: ${response.statusCode}');
      final responseBody = await response.transform(SystemEncoding().decoder).join();
      print('Response: $responseBody');
    }

  } catch (e) {
    print('Error: $e');
  }
}
