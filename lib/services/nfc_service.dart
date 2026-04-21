import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/ndef_record.dart';
import 'package:nfc_manager/nfc_manager_ios.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

// Re-export NfcAvailability so screens can import it from this file.
export 'package:nfc_manager/nfc_manager.dart' show NfcAvailability;

class NfcService {
  static final NfcService _instance = NfcService._internal();
  factory NfcService() => _instance;
  NfcService._internal();

  Future<NfcAvailability> checkAvailability() async {
    try {
      return await NfcManager.instance.checkAvailability();
    } catch (_) {
      return NfcAvailability.unsupported;
    }
  }

  /// Writes [jsonText] as an NDEF WKT Text record to a tag.
  Future<void> writeTag({
    required String jsonText,
    required VoidCallback onSuccess,
    required void Function(String error) onError,
  }) async {
    try {
      await NfcManager.instance.startSession(
        pollingOptions: {NfcPollingOption.iso14443},
        onDiscovered: (NfcTag tag) async {
          try {
            final isAndroid = defaultTargetPlatform == TargetPlatform.android;
            final ndefAndroid = isAndroid ? NdefAndroid.from(tag) : null;
            final ndefIos = isAndroid ? null : NdefIos.from(tag);

            if (ndefIos == null && ndefAndroid == null) {
              await NfcManager.instance.stopSession(
                errorMessageIos: 'Tag does not support NDEF.',
              );
              onError('Tag does not support NDEF format.');
              return;
            }

            if (ndefAndroid != null && !ndefAndroid.isWritable) {
              await NfcManager.instance.stopSession(
                errorMessageIos: 'Tag is read-only.',
              );
              onError('This tag is read-only and cannot be written.');
              return;
            }

            if (ndefIos != null && ndefIos.status == NdefStatusIos.readOnly) {
              await NfcManager.instance.stopSession(
                errorMessageIos: 'Tag is read-only.',
              );
              onError('This tag is read-only and cannot be written.');
              return;
            }

            // Validate JSON before writing
            json.decode(jsonText);

            final record = _createTextRecord(jsonText);
            final message = NdefMessage(records: [record]);

            if (ndefAndroid != null) {
              await ndefAndroid.writeNdefMessage(message);
            } else if (ndefIos != null) {
              await ndefIos.writeNdef(message);
            }

            await NfcManager.instance.stopSession(
              alertMessageIos: 'Tag written successfully!',
            );
            onSuccess();
          } catch (e) {
            await NfcManager.instance.stopSession(
              errorMessageIos: 'Write failed.',
            );
            onError('Write failed: ${e.toString()}');
          }
        },
      );
    } catch (e) {
      onError('Could not start NFC session: ${e.toString()}');
    }
  }

  /// Reads NDEF records from a tag and returns the text/JSON content.
  Future<void> readTag({
    required void Function(String rawText, Map<String, dynamic>? parsedJson)
    onResult,
    required void Function(String error) onError,
  }) async {
    try {
      await NfcManager.instance.startSession(
        pollingOptions: {NfcPollingOption.iso14443},
        onDiscovered: (NfcTag tag) async {
          try {
            final isAndroid = defaultTargetPlatform == TargetPlatform.android;
            final ndefAndroid = isAndroid ? NdefAndroid.from(tag) : null;
            final ndefIos = isAndroid ? null : NdefIos.from(tag);

            if (ndefIos == null && ndefAndroid == null) {
              await NfcManager.instance.stopSession(
                errorMessageIos: 'Tag does not support NDEF.',
              );
              onError('Tag does not support NDEF format.');
              return;
            }

            final NdefMessage? message = ndefAndroid?.cachedNdefMessage ??
                ndefIos?.cachedNdefMessage;

            if (message == null || message.records.isEmpty) {
              await NfcManager.instance.stopSession(
                errorMessageIos: 'Tag is empty.',
              );
              onError('Tag is empty or contains no NDEF records.');
              return;
            }

            String rawText = '';
            for (final record in message.records) {
              if (record.typeNameFormat == TypeNameFormat.wellKnown) {
                final type = String.fromCharCodes(record.type);
                if (type == 'T') {
                  final payload = record.payload;
                  if (payload.isEmpty) continue;
                  final langCodeLength = payload[0] & 0x3F;
                  rawText = utf8.decode(
                    payload.sublist(1 + langCodeLength),
                  );
                  break;
                }
              } else if (record.typeNameFormat == TypeNameFormat.media) {
                final mimeType = String.fromCharCodes(record.type);
                if (mimeType == 'application/json') {
                  rawText = utf8.decode(record.payload);
                  break;
                }
              }
            }

            await NfcManager.instance.stopSession(
              alertMessageIos: 'Tag read successfully!',
            );

            if (rawText.isEmpty) {
              onError('No readable text found on this tag.');
              return;
            }

            Map<String, dynamic>? parsedJson;
            try {
              parsedJson = jsonDecode(rawText) as Map<String, dynamic>;
            } catch (_) {
              // Not valid JSON — pass raw text only
            }

            onResult(rawText, parsedJson);
          } catch (e) {
            await NfcManager.instance.stopSession(
              errorMessageIos: 'Read failed.',
            );
            onError('Read failed: ${e.toString()}');
          }
        },
      );
    } catch (e) {
      onError('Could not start NFC session: ${e.toString()}');
    }
  }

  Future<void> stopSession() async {
    try {
      await NfcManager.instance.stopSession();
    } catch (_) {}
  }

  NdefRecord _createTextRecord(String text) {
    const languageCode = 'en';
    final languageCodeBytes = utf8.encode(languageCode);
    final textBytes = utf8.encode(text);
    final payload = Uint8List(
      1 + languageCodeBytes.length + textBytes.length,
    );
    payload[0] = languageCodeBytes.length; // UTF-8 encoding flag + lang length
    payload.setAll(1, languageCodeBytes);
    payload.setAll(1 + languageCodeBytes.length, textBytes);
    return NdefRecord(
      typeNameFormat: TypeNameFormat.wellKnown,
      type: Uint8List.fromList([0x54]), // 'T'
      identifier: Uint8List(0),
      payload: payload,
    );
  }
}
