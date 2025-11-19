import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class FurnitureProvider extends ChangeNotifier {
  final ImagePicker _picker = ImagePicker();
  final List<XFile> _selectedImages = [];
  List<XFile> get selectedImages => _selectedImages;

  String? _generatedText;
  String? get generatedText => _generatedText;

  Uint8List? _generatedImageBytes;
  Uint8List? get generatedImageBytes => _generatedImageBytes;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  // ... (existing methods: pickImagesFromGallery, pickImageFromCamera) ...
  // ライブラリから複数枚の画像を選択
  Future<void> pickImagesFromGallery() async {
    final List<XFile> images = await _picker.pickMultiImage();
    if (images.isNotEmpty) {
      _selectedImages.addAll(images);
      notifyListeners();
    }
  }

  // カメラで撮影
  Future<void> pickImageFromCamera() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.camera);
    if (image != null) {
      _selectedImages.add(image);
      notifyListeners();
    }
  }

  // 画像をクリア
  void clearImages() {
    _selectedImages.clear();
    _generatedText = null;
    _generatedImageBytes = null;
    notifyListeners();
  }

  // AIサーバーに画像を送信
  Future<void> uploadImagesAndPlaceFurniture() async {
    if (_selectedImages.isEmpty) {
      return;
    }

    _isLoading = true;
    _generatedText = null;
    _generatedImageBytes = null;
    notifyListeners();

    try {
      final apiKey = dotenv.env['GEMINI_API_KEY'];
      if (apiKey == null) {
        throw Exception('GEMINI_API_KEY not found in .env');
      }

      // 1. Geminiで部屋の状況を解析し、画像生成用のプロンプトを作成
      final model = GenerativeModel(
        model: 'gemini-flash-latest',
        apiKey: apiKey,
      );

      final prompt = 'この部屋の画像を見て、インテリアコーディネーターとして家具の配置やスタイルを提案してください。'
          'また、この部屋に家具を配置した後の様子を描写する、画像生成AI（Imagen）用のプロンプトを英語で作成してください。'
          '出力形式は以下の通りにしてください。\n'
          '--解説--\n'
          '(日本語での家具配置の提案と解説)\n'
          '--PROMPT--\n'
          '(Imagen用の英語プロンプト)';

      final imageParts = await Future.wait(_selectedImages.map((img) async {
        final bytes = await img.readAsBytes();
        final mimeType = img.path.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg';
        return DataPart(mimeType, bytes);
      }));

      final content = [
        Content.multi([
          TextPart(prompt),
          ...imageParts,
        ])
      ];

      final response = await model.generateContent(content);
      final fullText = response.text ?? '';
      
      // 解説とプロンプトを分離
      String explanation = fullText;
      String imagenPrompt = '';
      
      if (fullText.contains('--PROMPT--')) {
        final parts = fullText.split('--PROMPT--');
        explanation = parts[0].replaceAll('--解説--', '').trim();
        imagenPrompt = parts[1].trim();
      }

      _generatedText = explanation;
      notifyListeners(); // テキストだけ先に表示更新（オプション）

      // 2. Imagen APIを呼び出して画像を生成
      if (imagenPrompt.isNotEmpty) {
        await _generateImage(apiKey, imagenPrompt);
      }

    } catch (e) {
      _generatedText = 'エラーが発生しました: $e';
      debugPrint('Error generating content: $e');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _generateImage(String apiKey, String prompt) async {
    try {
      final url = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/imagen-4.0-generate-001:predict?key=$apiKey');
      
      final response = await http.post(
        url,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'instances': [
            {'prompt': prompt}
          ],
          'parameters': {
            'sampleCount': 1,
            // 'aspectRatio': '1:1', // 必要に応じて変更
          }
        }),
      );

      if (response.statusCode == 200) {
        debugPrint('Imagen Response: ${response.body}'); // Debug logging
        final json = jsonDecode(response.body);
        if (json['predictions'] != null && (json['predictions'] as List).isNotEmpty) {
          final prediction = json['predictions'][0];
          // Try different possible key names
          final bytesBase64 = prediction['bytesBase64Encoded'] ?? prediction['bytesBase64String'];
          
          if (bytesBase64 != null && bytesBase64 is String) {
            _generatedImageBytes = base64Decode(bytesBase64);
          } else {
             _generatedText = '$_generatedText\n\n(画像データが見つかりませんでした: JSON構造が異なります)';
             debugPrint('Unexpected JSON structure: $json');
          }
        }
      } else if (response.statusCode == 400) {
        debugPrint('Imagen API Error: ${response.statusCode} ${response.body}');
        _generatedText = '$_generatedText\n\n(※画像生成は課金アカウントが必要なためスキップされました)';
      } else {
        debugPrint('Imagen API Error: ${response.statusCode} ${response.body}');
        _generatedText = '$_generatedText\n\n(画像生成に失敗しました: ${response.statusCode})';
      }
    } catch (e) {
      debugPrint('Error calling Imagen API: $e');
      _generatedText = '$_generatedText\n\n(画像生成エラー: $e)';
    }
  }
}
