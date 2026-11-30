import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../theme.dart';

/// Что вернул экран сканера: код или просьбу ввести его вручную.
class BarcodeScanOutcome {
  const BarcodeScanOutcome.scanned(this.code) : manual = false;

  const BarcodeScanOutcome.manual() : code = null, manual = true;

  final String? code;
  final bool manual;
}

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({super.key});

  @override
  State<BarcodeScannerScreen> createState() => _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState extends State<BarcodeScannerScreen> {
  late final MobileScannerController _controller;
  bool _handled = false;

  @override
  void initState() {
    super.initState();
    _controller = MobileScannerController(
      formats: const <BarcodeFormat>[
        BarcodeFormat.ean13,
        BarcodeFormat.ean8,
        BarcodeFormat.upcA,
        BarcodeFormat.upcE,
        BarcodeFormat.code128,
        BarcodeFormat.itf14,
      ],
      detectionSpeed: DetectionSpeed.noDuplicates,
      facing: CameraFacing.back,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled || !mounted) return;
    for (final Barcode barcode in capture.barcodes) {
      final String raw = barcode.rawValue ?? '';
      final String digits = raw.replaceAll(RegExp(r'\D'), '');
      if (digits.length >= 8 && digits.length <= 14) {
        _handled = true;
        Navigator.of(context).pop(BarcodeScanOutcome.scanned(digits));
        return;
      }
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
    } catch (_) {
      // некоторые камеры и браузеры не умеют управлять вспышкой
    }
  }

  void _manual() {
    Navigator.of(context).pop(const BarcodeScanOutcome.manual());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: ValueListenableBuilder<MobileScannerState>(
        valueListenable: _controller,
        builder: (BuildContext context, MobileScannerState state, Widget? _) {
          final bool cameraError = state.error != null;
          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              MobileScanner(
                controller: _controller,
                onDetect: _onDetect,
                errorBuilder:
                    (BuildContext context, MobileScannerException error) {
                      return _ScannerError(error: error, onManual: _manual);
                    },
              ),
              if (!cameraError) const IgnorePointer(child: _ScannerOverlay()),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: Row(
                      children: <Widget>[
                        _RoundButton(
                          icon: Icons.close_rounded,
                          tooltip: 'Закрыть',
                          onTap: () => Navigator.of(context).maybePop(),
                        ),
                        const Expanded(
                          child: Text(
                            'Сканировать штрихкод',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        ValueListenableBuilder<MobileScannerState>(
                          valueListenable: _controller,
                          builder:
                              (
                                BuildContext context,
                                MobileScannerState state,
                                Widget? child,
                              ) {
                                if (state.torchState ==
                                    TorchState.unavailable) {
                                  return const SizedBox(width: 46);
                                }
                                return _RoundButton(
                                  icon: state.torchState == TorchState.on
                                      ? Icons.flashlight_on_rounded
                                      : Icons.flashlight_off_rounded,
                                  tooltip: 'Вспышка',
                                  onTap: _toggleTorch,
                                );
                              },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!cameraError)
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: 28,
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Text(
                          'Наведите камеру на штрихкод',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'EAN-13, EAN-8, UPC или ITF-14. Состав найдём '
                          'в Open Food Facts по коду товара.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.4,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextButton.icon(
                          onPressed: _manual,
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: Colors.white.withValues(
                              alpha: 0.14,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 11,
                            ),
                          ),
                          icon: const Icon(
                            Icons.keyboard_alt_outlined,
                            size: 18,
                          ),
                          label: const Text('Ввести код вручную'),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _ScannerError extends StatelessWidget {
  const _ScannerError({required this.error, required this.onManual});

  final MobileScannerException error;
  final VoidCallback onManual;

  String get _message {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'Нет доступа к камере. Разрешите его в настройках браузера '
            'или системы и попробуйте снова.';
      case MobileScannerErrorCode.unsupported:
        return 'Сканирование камерой на этом устройстве недоступно.';
      default:
        return 'Не удалось включить камеру. Попробуйте ещё раз или введите '
            'код вручную.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.no_photography_outlined,
                size: 44,
                color: Colors.white54,
              ),
              const SizedBox(height: 14),
              const Text(
                'Камера недоступна',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: onManual,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.brandDeep,
                ),
                icon: const Icon(Icons.keyboard_alt_outlined, size: 18),
                label: const Text('Ввести код вручную'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.35),
        shape: const CircleBorder(),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 46,
            height: 46,
            child: Icon(icon, color: Colors.white, size: 23),
          ),
        ),
      ),
    );
  }
}

class _ScannerOverlay extends StatelessWidget {
  const _ScannerOverlay();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size size = constraints.biggest;
        final double width = math.min(size.width - 56, 320);
        final Rect window = Rect.fromCenter(
          center: Offset(size.width / 2, size.height * 0.42),
          width: width,
          height: 156,
        );
        return CustomPaint(size: size, painter: _ScannerOverlayPainter(window));
      },
    );
  }
}

class _ScannerOverlayPainter extends CustomPainter {
  const _ScannerOverlayPainter(this.window);

  final Rect window;

  @override
  void paint(Canvas canvas, Size size) {
    final Rect full = Offset.zero & size;
    final RRect cutout = RRect.fromRectAndRadius(
      window,
      const Radius.circular(22),
    );

    canvas.saveLayer(full, Paint());
    canvas.drawRect(full, Paint()..color = Colors.black.withValues(alpha: 0.5));
    canvas.drawRRect(cutout, Paint()..blendMode = BlendMode.clear);
    canvas.restore();

    final Paint border = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(cutout, border);

    final Paint corner = Paint()
      ..color = AppColors.lime
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.4
      ..strokeCap = StrokeCap.round;
    const double length = 24;
    final Path path = Path()
      // левый верх
      ..moveTo(window.left, window.top + length)
      ..lineTo(window.left, window.top + 8)
      ..quadraticBezierTo(window.left, window.top, window.left + 8, window.top)
      ..lineTo(window.left + length, window.top)
      // правый верх
      ..moveTo(window.right - length, window.top)
      ..lineTo(window.right - 8, window.top)
      ..quadraticBezierTo(
        window.right,
        window.top,
        window.right,
        window.top + 8,
      )
      ..lineTo(window.right, window.top + length)
      // правый низ
      ..moveTo(window.right, window.bottom - length)
      ..lineTo(window.right, window.bottom - 8)
      ..quadraticBezierTo(
        window.right,
        window.bottom,
        window.right - 8,
        window.bottom,
      )
      ..lineTo(window.right - length, window.bottom)
      // левый низ
      ..moveTo(window.left + length, window.bottom)
      ..lineTo(window.left + 8, window.bottom)
      ..quadraticBezierTo(
        window.left,
        window.bottom,
        window.left,
        window.bottom - 8,
      )
      ..lineTo(window.left, window.bottom - length);
    canvas.drawPath(path, corner);
  }

  @override
  bool shouldRepaint(covariant _ScannerOverlayPainter oldDelegate) =>
      oldDelegate.window != window;
}
