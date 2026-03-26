import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart' as fp;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:mime/mime.dart';

enum FileSource { camera, gallery, files }

/// App-specific file type to avoid conflict with file_picker FileType
enum AppFileType { image, pdf, document, unknown }

class PickedFile {
  final String path;
  final String name;
  final String? mimeType;
  final int size;
  final AppFileType type;

  PickedFile({
    required this.path,
    required this.name,
    this.mimeType,
    required this.size,
    required this.type,
  });

  bool get isImage => type == AppFileType.image;
  bool get isPdf => type == AppFileType.pdf;
  bool get isDocument => type == AppFileType.document;

  String get fileExtension => p.extension(name).toLowerCase();

  String get displaySize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) {
      return '${(size / 1024).toStringAsFixed(1)} KB';
    }
    return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

class FilePickerHelper {
  static final ImagePicker _imagePicker = ImagePicker();

  /// Main picker
  static Future<PickedFile?> pickFile({
    required FileSource source,
  }) async {
    try {
      switch (source) {
        case FileSource.camera:
          return await _pickFromCamera();

        case FileSource.gallery:
          return await _pickFromGallery();

        case FileSource.files:
          return await _pickFromFiles();
      }
    } catch (e) {
      debugPrint('Error picking file: $e');
      return null;
    }
  }

  /// Camera
  static Future<PickedFile?> _pickFromCamera() async {
    final XFile? image = await _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1920,
      maxHeight: 1080,
    );

    if (image == null) return null;

    final file = File(image.path);

    return PickedFile(
      path: image.path,
      name: p.basename(image.path),
      mimeType: lookupMimeType(image.path),
      size: await file.length(),
      type: AppFileType.image,
    );
  }

  /// Gallery
  static Future<PickedFile?> _pickFromGallery() async {
    final XFile? image = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1920,
      maxHeight: 1080,
    );

    if (image == null) return null;

    final file = File(image.path);

    return PickedFile(
      path: image.path,
      name: p.basename(image.path),
      mimeType: lookupMimeType(image.path),
      size: await file.length(),
      type: AppFileType.image,
    );
  }

  /// File system picker (PDF + images)
  static Future<PickedFile?> _pickFromFiles() async {
    fp.FilePickerResult? result = await fp.FilePicker.platform.pickFiles(
      type: fp.FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'heic'],
      allowMultiple: false,
      withData: false,
    );

    if (result == null || result.files.isEmpty) return null;

    final platformFile = result.files.first;
    final filePath = platformFile.path;

    if (filePath == null) return null;

    final ext = p.extension(filePath).toLowerCase();

    AppFileType fileType;

    if (['.jpg', '.jpeg', '.png', '.heic'].contains(ext)) {
      fileType = AppFileType.image;
    } else if (ext == '.pdf') {
      fileType = AppFileType.pdf;
    } else {
      fileType = AppFileType.document;
    }

    return PickedFile(
      path: filePath,
      name: platformFile.name,
      mimeType: lookupMimeType(filePath),
      size: platformFile.size,
      type: fileType,
    );
  }

  /// Multiple image picker
  static Future<List<PickedFile>?> pickMultipleImages() async {
    final List<XFile>? images = await _imagePicker.pickMultiImage(
      imageQuality: 85,
      maxWidth: 1920,
      maxHeight: 1080,
    );

    if (images == null || images.isEmpty) return null;

    final List<PickedFile> files = [];

    for (var image in images) {
      final file = File(image.path);

      files.add(
        PickedFile(
          path: image.path,
          name: p.basename(image.path),
          mimeType: lookupMimeType(image.path),
          size: await file.length(),
          type: AppFileType.image,
        ),
      );
    }

    return files;
  }
}
