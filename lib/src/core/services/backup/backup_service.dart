import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:crypto/crypto.dart' as crypto;
import 'package:encrypt/encrypt.dart' as enc;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/services/hive_storage/hive_storage_service.dart';

/// Metadata inspection result for a backup file
class BackupFileInfo {
  final bool isValid;
  final bool isEncrypted;
  final int version;
  final int subscriptionsCount;
  final DateTime? exportedAt;
  final String? errorMessage;
  final List<String> previewSubscriptionNames;

  const BackupFileInfo({
    required this.isValid,
    required this.isEncrypted,
    this.version = 1,
    this.subscriptionsCount = 0,
    this.exportedAt,
    this.errorMessage,
    this.previewSubscriptionNames = const [],
  });

  factory BackupFileInfo.invalid(String message) {
    return BackupFileInfo(
      isValid: false,
      isEncrypted: false,
      errorMessage: message,
    );
  }
}

/// Result of a backup restore operation
class BackupRestoreResult {
  final bool success;
  final int restoredSubscriptionsCount;
  final String message;
  final String? error;

  const BackupRestoreResult({
    required this.success,
    required this.restoredSubscriptionsCount,
    required this.message,
    this.error,
  });
}

class InvalidPasswordException implements Exception {
  final String message;
  InvalidPasswordException([this.message = 'Incorrect password. Decryption failed.']);
  @override
  String toString() => message;
}

class PasswordRequiredException implements Exception {
  final String message;
  PasswordRequiredException([this.message = 'This backup is encrypted. Please enter the password.']);
  @override
  String toString() => message;
}

class InvalidBackupFormatException implements Exception {
  final String message;
  InvalidBackupFormatException([this.message = 'Invalid or corrupted backup file format.']);
  @override
  String toString() => message;
}

class BackupService {
  final HiveStorageService _hiveStorage;

  BackupService([HiveStorageService? hiveStorage])
      : _hiveStorage = hiveStorage ?? HiveStorageService();

  // --- Key Derivation & Crypto Helpers ---

  static const int pbkdf2Iterations = 100000;
  static const int _maxIterations = 1000000;

  /// PBKDF2-HMAC-SHA256 producing one 32-byte block (a 256-bit key).
  Uint8List _pbkdf2(String password, List<int> salt, int iterations) {
    final hmac = crypto.Hmac(crypto.sha256, utf8.encode(password));
    var block = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final key = Uint8List.fromList(block);
    for (var i = 1; i < iterations; i++) {
      block = hmac.convert(block).bytes;
      for (var j = 0; j < key.length; j++) {
        key[j] ^= block[j];
      }
    }
    return key;
  }

  /// Key derivation of version 1 backups, kept so they can still be restored
  Uint8List _deriveAes256Key(String password, List<int> salt, {int iterations = 1000}) {
    final passwordBytes = utf8.encode(password);
    var key = crypto.Hmac(crypto.sha256, passwordBytes).convert(salt).bytes;
    for (int i = 1; i < iterations; i++) {
      key = crypto.Hmac(crypto.sha256, passwordBytes).convert(key).bytes;
    }
    return Uint8List.fromList(key);
  }

  /// Generates cryptographically secure random bytes
  Uint8List _generateRandomBytes(int length) {
    final rng = Random.secure();
    final bytes = Uint8List(length);
    for (int i = 0; i < length; i++) {
      bytes[i] = rng.nextInt(256);
    }
    return bytes;
  }

  // --- Backup Creation (Export) ---

  /// Generates the raw unencrypted backup Map containing all subscriptions and preferences
  Map<String, dynamic> generateRawBackupPayload() {
    final subs = _hiveStorage.getAllSubscriptions();
    final prefs = HiveStorageService.transferablePreferences(
      _hiveStorage.getAllPreferences(),
    );

    return {
      'app': 'SubCheck',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'subscriptionsCount': subs.length,
      'subscriptions': subs.map((s) => s.toJson()).toList(),
      'preferences': prefs,
    };
  }

  /// Exports subscriptions and preferences to JSON (encrypted or plaintext)
  /// If [password] is provided, data is encrypted with AES-256-GCM.
  String exportBackupJson({String? password}) {
    final rawPayload = generateRawBackupPayload();
    final plainJsonString = jsonEncode(rawPayload);

    if (password != null && password.trim().isNotEmpty) {
      // 1. Generate salt and IV
      final salt = _generateRandomBytes(16);
      final ivBytes = _generateRandomBytes(12);
      final iv = enc.IV(ivBytes);

      // 2. Derive 256-bit AES key
      final keyBytes = _pbkdf2(password.trim(), salt, pbkdf2Iterations);

      // 3. Encrypt payload (GCM also authenticates it)
      final encrypter = enc.Encrypter(enc.AES(enc.Key(keyBytes), mode: enc.AESMode.gcm));
      final encrypted = encrypter.encrypt(plainJsonString, iv: iv);

      final encryptedEnvelope = {
        'subcheck_backup': true,
        'version': 2,
        'encrypted': true,
        'cipher': 'AES-256-GCM',
        'kdf': 'PBKDF2-HMAC-SHA256',
        'iterations': pbkdf2Iterations,
        'salt': base64UrlEncode(salt),
        'iv': base64UrlEncode(ivBytes),
        'payload': encrypted.base64,
        'exportedAt': rawPayload['exportedAt'],
        'subscriptionsCount': rawPayload['subscriptionsCount'],
      };

      return const JsonEncoder.withIndent('  ').convert(encryptedEnvelope);
    } else {
      // Plain unencrypted JSON backup with header
      final plainEnvelope = {
        'subcheck_backup': true,
        'version': 1,
        'encrypted': false,
        'exportedAt': rawPayload['exportedAt'],
        'subscriptionsCount': rawPayload['subscriptionsCount'],
        'subscriptions': rawPayload['subscriptions'],
        'preferences': rawPayload['preferences'],
      };

      return const JsonEncoder.withIndent('  ').convert(plainEnvelope);
    }
  }

  // --- Backup Inspection ---

  /// Inspects a backup JSON string and returns metadata without modifying storage
  BackupFileInfo inspectBackup(String jsonString) {
    try {
      final decoded = jsonDecode(jsonString.trim());
      if (decoded is! Map<String, dynamic>) {
        return BackupFileInfo.invalid('The file is not a valid SubCheck backup JSON object.');
      }

      final isEncrypted = decoded['encrypted'] == true;
      final version = decoded['version'] as int? ?? 1;
      final exportedAtStr = decoded['exportedAt'] as String?;
      final exportedAt = exportedAtStr != null ? DateTime.tryParse(exportedAtStr) : null;

      if (isEncrypted) {
        final count = decoded['subscriptionsCount'] as int? ?? 0;
        return BackupFileInfo(
          isValid: true,
          isEncrypted: true,
          version: version,
          subscriptionsCount: count,
          exportedAt: exportedAt,
        );
      }

      // Check unencrypted subscriptions
      List<dynamic>? subsList;
      if (decoded.containsKey('subscriptions') && decoded['subscriptions'] is List) {
        subsList = decoded['subscriptions'] as List<dynamic>;
      }

      final count = subsList?.length ?? (decoded['subscriptionsCount'] as int? ?? 0);
      final previewNames = <String>[];
      if (subsList != null) {
        for (final item in subsList.take(4)) {
          if (item is Map && item.containsKey('name')) {
            previewNames.add(item['name'].toString());
          }
        }
      }

      return BackupFileInfo(
        isValid: true,
        isEncrypted: false,
        version: version,
        subscriptionsCount: count,
        exportedAt: exportedAt,
        previewSubscriptionNames: previewNames,
      );
    } catch (e) {
      return BackupFileInfo.invalid('Failed to parse backup file: $e');
    }
  }

  // --- Decryption & Restore ---

  /// Decrypts an encrypted backup string using the supplied password
  Map<String, dynamic> decryptPayload(String jsonString, String password) {
    final decoded = jsonDecode(jsonString.trim());
    if (decoded is! Map<String, dynamic>) {
      throw InvalidBackupFormatException();
    }

    if (decoded['encrypted'] != true) {
      return decoded;
    }

    final saltStr = decoded['salt'] as String?;
    final ivStr = decoded['iv'] as String?;
    final payloadCipherBase64 = decoded['payload'] as String?;
    final expectedChecksum = decoded['checksum'] as String?;

    if (saltStr == null || ivStr == null || payloadCipherBase64 == null) {
      throw InvalidBackupFormatException('Backup file is missing encryption parameters (salt, IV, or payload).');
    }

    try {
      final salt = base64Url.decode(saltStr);
      final ivBytes = base64Url.decode(ivStr);
      final iv = enc.IV(ivBytes);

      final isVersion1 = (decoded['version'] as int? ?? 1) < 2;
      final iterations = decoded['iterations'] as int? ?? pbkdf2Iterations;
      if (!isVersion1 && (iterations < 1 || iterations > _maxIterations)) {
        throw InvalidBackupFormatException('Backup file has invalid encryption settings.');
      }
      final keyBytes = isVersion1
          ? _deriveAes256Key(password.trim(), salt)
          : _pbkdf2(password.trim(), salt, iterations);

      final encrypter = enc.Encrypter(
        enc.AES(enc.Key(keyBytes), mode: isVersion1 ? enc.AESMode.cbc : enc.AESMode.gcm),
      );
      final decryptedPlain = encrypter.decrypt64(payloadCipherBase64, iv: iv);

      // Verify SHA-256 checksum to guarantee password was correct
      if (expectedChecksum != null && expectedChecksum.isNotEmpty) {
        final actualChecksum = crypto.sha256.convert(utf8.encode(decryptedPlain)).toString();
        if (actualChecksum != expectedChecksum) {
          throw InvalidPasswordException();
        }
      }

      final decryptedData = jsonDecode(decryptedPlain);
      if (decryptedData is! Map<String, dynamic>) {
        throw InvalidBackupFormatException('Decrypted payload is not a valid JSON object.');
      }

      return decryptedData;
    } catch (e) {
      if (e is InvalidPasswordException || e is InvalidBackupFormatException) {
        rethrow;
      }
      throw InvalidPasswordException('Incorrect password or corrupted encrypted data.');
    }
  }

  /// Restores subscriptions and preferences from raw backup JSON or encrypted JSON
  /// [overwrite]: if true, clears existing subscriptions first. If false, merges without deleting existing ones.
  Future<BackupRestoreResult> restoreBackup(
    String jsonString, {
    String? password,
    bool overwrite = false,
  }) async {
    try {
      final fileInfo = inspectBackup(jsonString);
      if (!fileInfo.isValid) {
        return BackupRestoreResult(
          success: false,
          restoredSubscriptionsCount: 0,
          message: fileInfo.errorMessage ?? 'Invalid backup file.',
          error: fileInfo.errorMessage,
        );
      }

      Map<String, dynamic> data;
      if (fileInfo.isEncrypted) {
        if (password == null || password.trim().isEmpty) {
          throw PasswordRequiredException();
        }
        data = decryptPayload(jsonString, password);
      } else {
        data = jsonDecode(jsonString.trim()) as Map<String, dynamic>;
      }

      final subsRaw = data['subscriptions'];
      if (subsRaw == null || subsRaw is! List) {
        return const BackupRestoreResult(
          success: false,
          restoredSubscriptionsCount: 0,
          message: 'No subscriptions found in backup file.',
        );
      }

      final List<SubscriptionModel> parsedSubs = [];
      for (final item in subsRaw) {
        if (item is Map) {
          try {
            parsedSubs.add(SubscriptionModel.fromJson(Map<String, dynamic>.from(item)));
          } catch (e) {
            debugPrint('Skipping malformed subscription in backup: $e');
          }
        }
      }

      if (parsedSubs.isEmpty && subsRaw.isNotEmpty) {
        return const BackupRestoreResult(
          success: false,
          restoredSubscriptionsCount: 0,
          message: 'Could not parse any valid subscriptions from the backup file.',
        );
      }

      if (overwrite) {
        await _hiveStorage.clearAllSubscriptions();
      }

      for (final sub in parsedSubs) {
        await _hiveStorage.saveSubscription(sub);
      }

      // Restore preferences if present
      if (data.containsKey('preferences') && data['preferences'] is Map) {
        final prefsMap = Map<String, dynamic>.from(data['preferences'] as Map);
        await _hiveStorage.saveAllPreferences(
          HiveStorageService.transferablePreferences(prefsMap),
        );
      }

      return BackupRestoreResult(
        success: true,
        restoredSubscriptionsCount: parsedSubs.length,
        message: 'Successfully restored ${parsedSubs.length} subscription${parsedSubs.length == 1 ? '' : 's'}.',
      );
    } on InvalidPasswordException catch (e) {
      return BackupRestoreResult(
        success: false,
        restoredSubscriptionsCount: 0,
        message: e.message,
        error: 'INVALID_PASSWORD',
      );
    } on PasswordRequiredException catch (e) {
      return BackupRestoreResult(
        success: false,
        restoredSubscriptionsCount: 0,
        message: e.message,
        error: 'PASSWORD_REQUIRED',
      );
    } catch (e) {
      return BackupRestoreResult(
        success: false,
        restoredSubscriptionsCount: 0,
        message: 'Failed to restore backup: $e',
        error: e.toString(),
      );
    }
  }

  // --- File Export & Native Share ---

  /// Saves backup content to a timestamped file in temporary storage
  Future<File> createBackupFile(String content, {bool isEncrypted = false}) async {
    final tempDir = await getTemporaryDirectory();
    final now = DateTime.now();
    final timestamp = '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final extension = isEncrypted ? 'subcheck.enc.json' : 'subcheck.json';
    final fileName = 'subcheck_backup_$timestamp.$extension';
    final file = File('${tempDir.path}/$fileName');
    await file.writeAsString(content);
    return file;
  }

  /// Exports backup to a file and opens native system share sheet (Google Drive, Files, Email, etc.)
  Future<void> exportAndShareBackup({
    String? password,
    Rect? sharePositionOrigin,
  }) async {
    final isEncrypted = password != null && password.trim().isNotEmpty;
    final jsonContent = exportBackupJson(password: password);
    final file = await createBackupFile(jsonContent, isEncrypted: isEncrypted);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'application/json')],
        subject: isEncrypted ? 'SubCheck Encrypted Backup' : 'SubCheck Backup',
        text: 'SubCheck backup file exported on ${DateTime.now().toLocal()}',
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }

  // --- File Import from Device / Google Drive ---

  /// Opens native file picker to let user select a backup JSON file from Google Drive or Local Storage
  Future<String?> pickBackupFileContent() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.any,
      );

      if (files.isEmpty) {
        return null;
      }

      final file = files.first;

      // 1. Try readAsBytes() (cross-platform, works on mobile, web, desktop)
      try {
        final bytes = await file.readAsBytes();
        if (bytes.isNotEmpty) {
          return utf8.decode(bytes);
        }
      } catch (_) {}

      // 2. Try file path fallback (Android, iOS, Desktop)
      if (file.path != null && file.path!.isNotEmpty) {
        final ioFile = File(file.path!);
        if (await ioFile.exists()) {
          return await ioFile.readAsString();
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error picking backup file: $e');
      rethrow;
    }
  }
}
