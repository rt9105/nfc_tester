import 'dart:convert';
import 'package:flutter/material.dart';
import '../services/nfc_service.dart';
import '../widgets/scan_animation.dart';

enum _WriteState { idle, scanning, success, error }

class WriteScreen extends StatefulWidget {
  const WriteScreen({super.key});

  @override
  State<WriteScreen> createState() => _WriteScreenState();
}

class _WriteScreenState extends State<WriteScreen> {
  final _controller = TextEditingController();
  final _nfcService = NfcService();

  _WriteState _state = _WriteState.idle;
  String _errorMessage = '';
  String _statusMessage = '';
  bool _isValidJson = false;
  bool _nfcAvailable = true;

  @override
  void initState() {
    super.initState();
    _checkNfc();
    _controller.addListener(_validateJson);
  }

  Future<void> _checkNfc() async {
    final availability = await _nfcService.checkAvailability();
    if (mounted) {
      setState(() {
        _nfcAvailable = availability == NfcAvailability.enabled;
      });
    }
  }

  void _validateJson() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      setState(() => _isValidJson = false);
      return;
    }
    try {
      json.decode(text);
      setState(() => _isValidJson = true);
    } catch (_) {
      setState(() => _isValidJson = false);
    }
  }

  Future<void> _startWrite() async {
    final text = _controller.text.trim();
    if (text.isEmpty || !_isValidJson) return;

    setState(() {
      _state = _WriteState.scanning;
      _statusMessage = 'Hold your device near an NFC tag...';
    });

    await _nfcService.writeTag(
      jsonText: text,
      onSuccess: () {
        if (mounted) {
          setState(() {
            _state = _WriteState.success;
            _statusMessage = 'Successfully written to NFC tag!';
          });
        }
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            _state = _WriteState.error;
            _errorMessage = error;
          });
        }
      },
    );
  }

  Future<void> _cancelWrite() async {
    await _nfcService.stopSession();
    if (mounted) {
      setState(() => _state = _WriteState.idle);
    }
  }

  void _reset() {
    setState(() {
      _state = _WriteState.idle;
      _errorMessage = '';
      _statusMessage = '';
    });
  }

  void _loadSampleJson() {
    const sample = '''{
  "id": "tag-001",
  "name": "Sample NFC Tag",
  "timestamp": "2026-04-21T10:00:00Z",
  "data": {
    "location": "Office",
    "type": "asset"
  }
}''';
    _controller.text = sample;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: const Text('Write NFC Tag'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.data_object),
                  tooltip: 'Load sample JSON',
                  onPressed: _loadSampleJson,
                ),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (!_nfcAvailable)
                    _NfcUnavailableBanner(colorScheme: colorScheme),
                  if (!_nfcAvailable) const SizedBox(height: 16),
                  _buildJsonEditor(colorScheme, textTheme),
                  const SizedBox(height: 24),
                  if (_state == _WriteState.scanning) ...[
                    _buildScanningCard(colorScheme, textTheme),
                  ] else if (_state == _WriteState.success) ...[
                    _buildResultCard(
                      colorScheme: colorScheme,
                      textTheme: textTheme,
                      isSuccess: true,
                      message: _statusMessage,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: _reset,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Write Another'),
                    ),
                  ] else if (_state == _WriteState.error) ...[
                    _buildResultCard(
                      colorScheme: colorScheme,
                      textTheme: textTheme,
                      isSuccess: false,
                      message: _errorMessage,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: _reset,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ] else ...[
                    _buildWriteButton(colorScheme),
                  ],
                  const SizedBox(height: 32),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJsonEditor(ColorScheme colorScheme, TextTheme textTheme) {
    final hasText = _controller.text.trim().isNotEmpty;
    final borderColor = hasText
        ? (_isValidJson ? Colors.green : colorScheme.error)
        : colorScheme.outline;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('JSON Content', style: textTheme.titleMedium),
            const Spacer(),
            if (hasText)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    _isValidJson ? Icons.check_circle : Icons.error,
                    size: 16,
                    color: _isValidJson ? Colors.green : colorScheme.error,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _isValidJson ? 'Valid JSON' : 'Invalid JSON',
                    style: textTheme.labelSmall?.copyWith(
                      color: _isValidJson ? Colors.green : colorScheme.error,
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 8),
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor, width: 1.5),
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          ),
          child: TextField(
            controller: _controller,
            maxLines: 12,
            minLines: 8,
            style: textTheme.bodyMedium?.copyWith(fontFamily: 'monospace'),
            decoration: InputDecoration(
              hintText: '{\n  "key": "value"\n}',
              hintStyle: textTheme.bodyMedium?.copyWith(
                fontFamily: 'monospace',
                color: colorScheme.onSurface.withValues(alpha: 0.4),
              ),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.all(16),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWriteButton(ColorScheme colorScheme) {
    final canWrite = _isValidJson && _nfcAvailable;
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: canWrite ? _startWrite : null,
        icon: const Icon(Icons.nfc),
        label: const Text('Hold Tag & Write'),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 16),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildScanningCard(ColorScheme colorScheme, TextTheme textTheme) {
    return Card(
      elevation: 0,
      color: colorScheme.primaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const ScanAnimation(size: 80),
            const SizedBox(height: 16),
            Text(
              _statusMessage,
              style: textTheme.titleMedium?.copyWith(
                color: colorScheme.onPrimaryContainer,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: _cancelWrite,
              icon: const Icon(Icons.close),
              label: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard({
    required ColorScheme colorScheme,
    required TextTheme textTheme,
    required bool isSuccess,
    required String message,
  }) {
    return Card(
      elevation: 0,
      color: isSuccess
          ? Colors.green.withValues(alpha: 0.15)
          : colorScheme.errorContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Icon(
              isSuccess ? Icons.check_circle : Icons.error,
              color: isSuccess ? Colors.green : colorScheme.error,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: textTheme.bodyMedium?.copyWith(
                  color: isSuccess
                      ? Colors.green.shade800
                      : colorScheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NfcUnavailableBanner extends StatelessWidget {
  final ColorScheme colorScheme;
  const _NfcUnavailableBanner({required this.colorScheme});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: colorScheme.errorContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.nfc_outlined, color: colorScheme.error),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'NFC is not available on this device or is disabled.',
                style: TextStyle(color: colorScheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
