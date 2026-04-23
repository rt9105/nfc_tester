import 'package:flutter/material.dart';
import '../services/nfc_service.dart';
import '../widgets/scan_animation.dart';
import '../widgets/json_viewer.dart';

enum _ReadState { idle, scanning, result, error }

class ReadScreen extends StatefulWidget {
  const ReadScreen({super.key});

  @override
  State<ReadScreen> createState() => _ReadScreenState();
}

class _ReadScreenState extends State<ReadScreen> {
  final _nfcService = NfcService();

  _ReadState _state = _ReadState.idle;
  String _rawText = '';
  Map<String, dynamic>? _parsedJson;
  String _errorMessage = '';
  bool _nfcAvailable = true;
  final List<String> _logs = [];

  @override
  void initState() {
    super.initState();
    _checkNfc();
  }

  Future<void> _checkNfc() async {
    final availability = await _nfcService.checkAvailability();
    if (mounted) {
      setState(() {
        _nfcAvailable = availability == NfcAvailability.enabled;
      });
    }
  }

  Future<void> _startScan() async {
    setState(() {
      _state = _ReadState.scanning;
      _rawText = '';
      _parsedJson = null;
      _errorMessage = '';
      _logs.clear();
    });

    await _nfcService.readTag(
      onLog: (message) {
        if (mounted) {
          setState(() => _logs.add(message));
        }
      },
      onRecoverableError: (warning) {
        if (mounted) {
          setState(() => _logs.add('⚠️ $warning'));
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(warning),
                duration: const Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
              ),
            );
        }
      },
      onSessionInvalidated: (reason) {
        if (mounted && _state == _ReadState.scanning) {
          setState(() {
            _logs.add('🛑 Session ended: $reason');
            _state = _ReadState.idle;
          });
        }
      },
      onResult: (rawText, parsedJson) {
        if (mounted) {
          setState(() {
            _state = _ReadState.result;
            _rawText = rawText;
            _parsedJson = parsedJson;
          });
        }
      },
      onError: (error) {
        if (mounted) {
          setState(() {
            _state = _ReadState.error;
            _errorMessage = error;
          });
        }
      },
    );
  }

  Future<void> _cancelScan() async {
    await _nfcService.stopSession();
    if (mounted) {
      setState(() {
        _logs.add('🛑 Scan cancelled by user');
        _state = _ReadState.idle;
      });
    }
  }

  void _reset() {
    setState(() {
      _state = _ReadState.idle;
      _rawText = '';
      _parsedJson = null;
      _errorMessage = '';
      _logs.clear();
    });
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
            const SliverAppBar.large(title: Text('Read NFC Tag')),
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  if (!_nfcAvailable) ...[
                    _buildUnavailableCard(colorScheme, textTheme),
                    const SizedBox(height: 24),
                  ],
                  _buildContent(colorScheme, textTheme),
                  const SizedBox(height: 32),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(ColorScheme colorScheme, TextTheme textTheme) {
    switch (_state) {
      case _ReadState.idle:
        return _buildIdleView(colorScheme, textTheme);
      case _ReadState.scanning:
        return _buildScanningView(colorScheme, textTheme);
      case _ReadState.result:
        return _buildResultView(colorScheme, textTheme);
      case _ReadState.error:
        return _buildErrorView(colorScheme, textTheme);
    }
  }

  Widget _buildIdleView(ColorScheme colorScheme, TextTheme textTheme) {
    return Column(
      children: [
        const SizedBox(height: 40),
        Container(
          width: 160,
          height: 160,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.primaryContainer,
          ),
          child: Icon(
            Icons.nfc,
            size: 80,
            color: colorScheme.onPrimaryContainer,
          ),
        ),
        const SizedBox(height: 32),
        Text(
          'Ready to Scan',
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Tap "Start Scanning" then hold your device\nnear an NFC tag to read its content.',
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.6),
          ),
          textAlign: TextAlign.center,
        ),
        if (_logs.isNotEmpty) ...[
          const SizedBox(height: 20),
          _buildLogPanel(colorScheme, textTheme),
        ],
        const SizedBox(height: 40),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _nfcAvailable ? _startScan : null,
            icon: const Icon(Icons.nfc),
            label: const Text('Start Scanning'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              textStyle: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildScanningView(ColorScheme colorScheme, TextTheme textTheme) {
    return Column(
      children: [
        const SizedBox(height: 40),
        const ScanAnimation(size: 140),
        const SizedBox(height: 32),
        Text(
          'Scanning...',
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Hold your device near an NFC tag.',
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(height: 24),
        if (_logs.isNotEmpty) _buildLogPanel(colorScheme, textTheme),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: _cancelScan,
          icon: const Icon(Icons.close),
          label: const Text('Cancel'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildResultView(ColorScheme colorScheme, TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSuccessBanner(colorScheme, textTheme),
        const SizedBox(height: 20),
        if (_parsedJson != null) ...[
          Row(
            children: [
              Icon(Icons.data_object, color: colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'JSON Data',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          JsonViewer(json: _parsedJson!),
        ] else ...[
          Row(
            children: [
              Icon(Icons.text_snippet, color: colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Raw Content',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _buildRawTextCard(colorScheme, textTheme),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _reset,
                icon: const Icon(Icons.refresh),
                label: const Text('Scan Again'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSuccessBanner(ColorScheme colorScheme, TextTheme textTheme) {
    return Card(
      elevation: 0,
      color: Colors.green.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tag Read Successfully',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade700,
                    ),
                  ),
                  Text(
                    _parsedJson != null
                        ? 'Valid JSON with ${_parsedJson!.length} top-level key(s)'
                        : 'Plain text content',
                    style: textTheme.bodySmall?.copyWith(
                      color: Colors.green.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRawTextCard(ColorScheme colorScheme, TextTheme textTheme) {
    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: SelectableText(
          _rawText,
          style: textTheme.bodyMedium?.copyWith(fontFamily: 'monospace'),
        ),
      ),
    );
  }

  Widget _buildErrorView(ColorScheme colorScheme, TextTheme textTheme) {
    return Column(
      children: [
        const SizedBox(height: 40),
        Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: colorScheme.errorContainer,
          ),
          child: Icon(
            Icons.error_outline,
            size: 60,
            color: colorScheme.error,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Read Failed',
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          _errorMessage,
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurface.withValues(alpha: 0.7),
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 40),
        FilledButton.icon(
          onPressed: _reset,
          icon: const Icon(Icons.refresh),
          label: const Text('Try Again'),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLogPanel(ColorScheme colorScheme, TextTheme textTheme) {
    return Card(
      elevation: 0,
      color: colorScheme.surfaceContainerHighest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.terminal, size: 16, color: colorScheme.onSurface.withValues(alpha: 0.5)),
                const SizedBox(width: 6),
                Text(
                  'Live Log',
                  style: textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 160),
              child: SingleChildScrollView(
                reverse: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _logs
                      .map((log) => Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Text(
                              log,
                              style: textTheme.bodySmall?.copyWith(
                                fontFamily: 'monospace',
                                fontSize: 11,
                                color: log.contains('⚠️')
                                    ? Colors.orange.shade700
                                    : log.contains('🛑')
                                        ? colorScheme.error
                                        : colorScheme.onSurface.withValues(alpha: 0.7),
                              ),
                            ),
                          ))
                      .toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUnavailableCard(ColorScheme colorScheme, TextTheme textTheme) {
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

