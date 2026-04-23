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
  ///
  /// On iOS the session stays alive after recoverable errors (non-NDEF tag,
  /// read-only tag, connection lost) so the user can try another tag.
  /// [onRecoverableError] is called for those situations.
  /// [onSessionInvalidated] is called when iOS kills the session (timeout,
  /// user cancel, etc.).
  /// [onLog] emits timestamped debug messages for every relevant event.
  Future<void> writeTag({
    required String jsonText,
    required VoidCallback onSuccess,
    required void Function(String error) onError,
    void Function(String warning)? onRecoverableError,
    void Function(String reason)? onSessionInvalidated,
    void Function(String message)? onLog,
  }) async {
    void log(String msg) {
      final ts = DateTime.now().toIso8601String().substring(11, 23);
      onLog?.call('[$ts] $msg');
    }

    // Validate JSON before starting session.
    try {
      json.decode(jsonText);
    } catch (e) {
      onError('Invalid JSON: ${e.toString()}');
      return;
    }

    final isAndroid = defaultTargetPlatform == TargetPlatform.android;

    Future<void> startWriteSession() async {
      try {
        log('Starting NFC write session (polling: iso14443)');

        await NfcManager.instance.startSession(
          pollingOptions: {NfcPollingOption.iso14443},
          onSessionErrorIos: (error) {
            log('Session invalidated by iOS: ${error.code.name} – ${error.message}');
            onSessionInvalidated?.call(error.message);
          },
          onDiscovered: (NfcTag tag) async {
            try {
              log('Tag discovered');

              final ndefAndroid = isAndroid ? NdefAndroid.from(tag) : null;
              final ndefIos = isAndroid ? null : NdefIos.from(tag);

              if (ndefIos == null && ndefAndroid == null) {
                log('Tag is not NDEF formatted – restarting session');
                onRecoverableError?.call('Tag not NDEF formatted. Try another tag.');
                // Stop and restart for a clean connection on next tag.
                await NfcManager.instance.stopSession();
                await startWriteSession();
                return;
              }

              if (ndefAndroid != null && !ndefAndroid.isWritable) {
                log('Tag is read-only (Android) – restarting session');
                onRecoverableError?.call('Tag is read-only. Try another tag.');
                await NfcManager.instance.stopSession();
                await startWriteSession();
                return;
              }

              if (ndefIos != null && ndefIos.status == NdefStatusIos.readOnly) {
                log('Tag is read-only (iOS) – restarting session');
                onRecoverableError?.call('Tag is read-only. Try another tag.');
                await NfcManager.instance.stopSession();
                await startWriteSession();
                return;
              }

              log('Tag is writable – writing NDEF message');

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
              log('Session stopped – tag written successfully');
              onSuccess();
            } catch (e) {
              log('Error writing tag: $e – restarting session');
              onRecoverableError?.call('Write error: ${e.toString()}. Try again.');
              // Restart session for a clean connection on next attempt.
              try {
                await NfcManager.instance.stopSession();
                await startWriteSession();
              } catch (_) {
                onError('Could not restart NFC session.');
              }
            }
          },
        );

        log('Session started – waiting for tags');
      } catch (e) {
        log('Failed to start NFC session: $e');
        onError('Could not start NFC session: ${e.toString()}');
      }
    }

    await startWriteSession();
  }

  /// Reads NDEF records from a tag and returns the text/JSON content.
  ///
  /// On iOS the session stays alive after recoverable errors (non-NDEF tag,
  /// empty tag, connection lost) so the user can try another tag without
  /// restarting. [onRecoverableError] is called for those situations.
  /// [onSessionInvalidated] is called when iOS kills the session (timeout,
  /// user cancel, etc.) so the UI can leave the scanning state.
  /// [onLog] emits timestamped debug messages for every relevant event.
  Future<void> readTag({
    required void Function(String rawText, Map<String, dynamic>? parsedJson)
        onResult,
    required void Function(String error) onError,
    void Function(String warning)? onRecoverableError,
    void Function(String reason)? onSessionInvalidated,
    void Function(String message)? onLog,
  }) async {
    void log(String msg) {
      final ts = DateTime.now().toIso8601String().substring(11, 23);
      onLog?.call('[$ts] $msg');
    }

    try {
      final isAndroid = defaultTargetPlatform == TargetPlatform.android;

      log('Starting NFC session (polling: iso14443)');

      await NfcManager.instance.startSession(
        pollingOptions: {NfcPollingOption.iso14443},
        // Keep the iOS NFC sheet open so the user can retry with another tag.
        invalidateAfterFirstReadIos: false,
        onSessionErrorIos: (error) {
          log('Session invalidated by iOS: ${error.code.name} – ${error.message}');
          onSessionInvalidated?.call(error.message);
        },
        onDiscovered: (NfcTag tag) async {
          try {
            log('Tag discovered');

            final ndefAndroid = isAndroid ? NdefAndroid.from(tag) : null;
            final ndefIos = isAndroid ? null : NdefIos.from(tag);

            if (ndefIos == null && ndefAndroid == null) {
              log('Tag is not NDEF formatted – waiting for next tag');
              onRecoverableError?.call('Tag not NDEF formatted. Try another tag.');
              return; // session stays alive
            }

            final NdefMessage? message =
                ndefAndroid?.cachedNdefMessage ?? ndefIos?.cachedNdefMessage;

            if (message == null || message.records.isEmpty) {
              log('Tag is empty (no NDEF records) – waiting for next tag');
              onRecoverableError?.call('Tag is empty. Try another tag.');
              return; // session stays alive
            }

            log('NDEF message with ${message.records.length} record(s)');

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
                  log('Decoded WKT Text record (${rawText.length} chars)');
                  break;
                }
              } else if (record.typeNameFormat == TypeNameFormat.media) {
                final mimeType = String.fromCharCodes(record.type);
                if (mimeType == 'application/json') {
                  rawText = utf8.decode(record.payload);
                  log('Decoded application/json record (${rawText.length} chars)');
                  break;
                }
              }
            }

            if (rawText.isEmpty) {
              log('No readable text found – waiting for next tag');
              onRecoverableError?.call('No readable text on this tag. Try another.');
              return; // session stays alive
            }

            // Success – stop session and deliver result.
            await NfcManager.instance.stopSession(
              alertMessageIos: 'Tag read successfully!',
            );
            log('Session stopped – tag read successfully');

            Map<String, dynamic>? parsedJson;
            try {
              parsedJson = jsonDecode(rawText) as Map<String, dynamic>;
              log('Content is valid JSON (${parsedJson.length} top-level keys)');
            } catch (_) {
              log('Content is plain text (not JSON)');
            }

            onResult(rawText, parsedJson);
          } catch (e) {
            log('Error processing tag: $e – waiting for next tag');
            onRecoverableError?.call('Read error: ${e.toString()}. Try again.');
            // Don't stop session — let user retry with another tag.
          }
        },
      );

      log('Session started – waiting for tags');
    } catch (e) {
      log('Failed to start NFC session: $e');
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
