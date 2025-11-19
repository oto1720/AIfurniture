import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/furniture_provider.dart';
import 'furniture_result_page.dart';

class FurniturePlacementPage extends StatelessWidget {
  const FurniturePlacementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => FurnitureProvider(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('AI Furniture Placement'),
          actions: [
            Consumer<FurnitureProvider>(
              builder: (context, provider, child) {
                if (provider.selectedImages.isNotEmpty && !provider.isLoading) {
                  return IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () => provider.clearImages(),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ],
        ),
        body: Consumer<FurnitureProvider>(
          builder: (context, provider, child) {
            if (provider.isLoading) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('AIが家具を配置しています...'),
                  ],
                ),
              );
            }

            // 結果が生成されたら画面遷移
            // Note: buildメソッド内で直接遷移させるのは推奨されないため、
            // 実際にはaddPostFrameCallback等を使うか、ボタン押下でawaitしてから遷移する方が安全ですが、
            // ここでは簡易的にボタン押下時の処理として実装します。
            // ただし、Providerの状態監視で遷移させる場合は工夫が必要です。
            // 今回は uploadImagesAndPlaceFurniture が完了したら遷移するようにボタンのコールバックで制御します。

            return Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // --- 操作ボタン ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () => provider.pickImageFromCamera(),
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('撮影する'),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => provider.pickImagesFromGallery(),
                        icon: const Icon(Icons.photo_library),
                        label: const Text('ライブラリ'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // --- 選択された画像のプレビュー ---
                  Expanded(
                    child: provider.selectedImages.isEmpty
                        ? const Center(child: Text('画像を選択してください'))
                        : GridView.builder(
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 4,
                              mainAxisSpacing: 4,
                            ),
                            itemCount: provider.selectedImages.length,
                            itemBuilder: (context, index) {
                              return Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.file(
                                    File(provider.selectedImages[index].path),
                                    fit: BoxFit.cover,
                                  ),
                                  Positioned(
                                    right: 4,
                                    top: 4,
                                    child: Container(
                                      decoration: const BoxDecoration(
                                        color: Colors.black54,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        '${index + 1}',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 20),

                  // --- AI実行ボタン ---
                  ElevatedButton(
                    onPressed: provider.selectedImages.isEmpty
                        ? null
                        : () async {
                            await provider.uploadImagesAndPlaceFurniture();
                            if (context.mounted &&
                                provider.generatedText != null) {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (context) => FurnitureResultPage(
                                    suggestionText: provider.generatedText!,
                                    generatedImageBytes: provider.generatedImageBytes,
                                    onRetry: () {
                                      // 再試行時の処理（必要なら画像をクリアするなど）
                                      // ここでは何もしない（画像を保持したまま戻る）
                                    },
                                  ),
                                ),
                              );
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: const Text('AIで家具を配置する'),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
