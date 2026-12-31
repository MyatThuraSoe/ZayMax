import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

class AttachmentTooLargeException implements Exception {
  const AttachmentTooLargeException(this.maxBytes);

  final int maxBytes;

  @override
  String toString() => 'Attachment exceeds $maxBytes bytes.';
}

class UnsupportedAttachmentException implements Exception {
  const UnsupportedAttachmentException();

  @override
  String toString() => 'Unsupported attachment type.';
}

/// Copies expense receipts into the application documents folder so the
/// database can keep a stable path. Files are never deleted when an expense is
/// soft-deleted; cleanup only happens during an explicit purge.
class ExpenseAttachmentStore {
  const ExpenseAttachmentStore();

  static const int maxFileSizeBytes = 10 * 1024 * 1024;
  static const Set<String> allowedExtensions = {
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.gif',
    '.bmp',
    '.pdf',
  };
  static const Set<String> _imageExtensions = {
    '.png',
    '.jpg',
    '.jpeg',
    '.webp',
    '.gif',
    '.bmp',
  };

  bool isImage(String path) =>
      _imageExtensions.contains(p.extension(path).toLowerCase());

  bool isPdf(String path) => p.extension(path).toLowerCase() == '.pdf';

  Future<String?> pickAndCopy() async {
    final file = await openFile(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Images and PDF',
          extensions: [
            'png',
            'jpg',
            'jpeg',
            'webp',
            'gif',
            'bmp',
            'pdf',
          ],
        ),
      ],
    );
    if (file == null) return null;
    return copyIntoStore(file.path);
  }

  Future<String> copyIntoStore(String sourcePath) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw FileSystemException('Attachment source not found.', sourcePath);
    }
    final extension = p.extension(sourcePath).toLowerCase();
    if (!allowedExtensions.contains(extension)) {
      throw const UnsupportedAttachmentException();
    }
    final length = await source.length();
    if (length > maxFileSizeBytes) {
      throw const AttachmentTooLargeException(maxFileSizeBytes);
    }
    final directory = await attachmentDirectory();
    await directory.create(recursive: true);
    final targetPath = p.join(
      directory.path,
      '${const Uuid().v4()}$extension',
    );
    await source.copy(targetPath);
    return targetPath;
  }

  Future<Directory> attachmentDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    return Directory(p.join(documents.path, 'attachments'));
  }

  /// Opens an attachment in its default desktop application. Returns false when
  /// the file is missing or could not be handed to the operating system.
  Future<bool> openExternally(String attachmentPath) async {
    final file = File(attachmentPath);
    if (!await file.exists()) return false;
    try {
      if (Platform.isWindows) {
        await Process.start(
          'explorer.exe',
          [file.path],
          mode: ProcessStartMode.detached,
        );
        return true;
      }
      if (Platform.isMacOS) {
        await Process.start(
          'open',
          [file.path],
          mode: ProcessStartMode.detached,
        );
        return true;
      }
      if (Platform.isLinux) {
        await Process.start(
          'xdg-open',
          [file.path],
          mode: ProcessStartMode.detached,
        );
        return true;
      }
      return await launchUrl(
        Uri.file(file.path),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
