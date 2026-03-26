import 'package:image_picker/image_picker.dart';

class ImageHelper {
  static final ImagePicker _picker = ImagePicker();

  static Future<XFile?> pickImage({bool fromCamera = false}) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
        imageQuality: 70, // Compressing to save bandwidth on API calls
        maxWidth: 1200,
      );
      return image;
    } catch (e) {
      print("Error picking image: $e");
      return null;
    }
  }
}
