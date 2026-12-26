import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/auth_provider.dart';
import '../widgets/app_snackbar.dart';
import '../widgets/auth_background.dart';
import '../widgets/glass_card.dart';
import '../widgets/primary_button.dart';
import '../widgets/shimmer.dart';

class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key});

  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  static const _len = 6;
  static const _resendSeconds = 30;

  final _controllers = List.generate(_len, (_) => TextEditingController());
  final _nodes = List.generate(_len, (_) => FocusNode());
  Timer? _timer;
  int _left = _resendSeconds;

  @override
  void initState() {
    super.initState();
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nodes[0].requestFocus();
    });
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _left = _resendSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left <= 1) {
        t.cancel();
      }
      setState(() => _left--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final n in _nodes) {
      n.dispose();
    }
    super.dispose();
  }

  String get _code => _controllers.map((c) => c.text).join();

  void _onChanged(int i, String v) {
    // Handle paste of a full code into any box.
    if (v.length > 1) {
      final digits = v.replaceAll(RegExp(r'\D'), '');
      for (var k = 0; k < _len; k++) {
        _controllers[k].text = k < digits.length ? digits[k] : '';
      }
      _nodes[(digits.length.clamp(1, _len)) - 1].requestFocus();
    } else if (v.isNotEmpty && i < _len - 1) {
      _nodes[i + 1].requestFocus();
    }
    setState(() {});
  }

  /// Keeps only what was just typed or pasted into a filled box, so the old
  /// digit is replaced instead of being read as part of a pasted code.
  TextInputFormatter _replaceDigit(int i) =>
      TextInputFormatter.withFunction((old, value) {
        final added = value.text.length - old.text.length;
        if (old.text.isEmpty || !old.selection.isCollapsed || added <= 0) {
          return value;
        }
        final start = old.selection.start;
        final typed = value.text.substring(start, start + added);
        // onChanged is skipped when the text stays the same, so move on here.
        if (typed == old.text && i < _len - 1) _nodes[i + 1].requestFocus();
        return TextEditingValue(
          text: typed,
          selection: TextSelection.collapsed(offset: typed.length),
        );
      });

  void _verify() => ref.read(authProvider.notifier).verifyOtp(_code);

  @override
  Widget build(BuildContext context) {
    final complete = _code.length == _len;
    final auth = ref.watch(authProvider);
    ref.listen<AuthState>(authProvider, (prev, next) {
      if (next.status == AuthStatus.verified) {
        ScaffoldMessenger.of(context).removeCurrentSnackBar();
        return;
      }
      AppSnackbar.showAuth(context, next);
      if (prev?.status == AuthStatus.loading &&
          next.status == AuthStatus.otpSent) {
        // Resend finished: restart countdown.
        _startTimer();
      }
    });
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: AuthBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: GlassCard(child: _form(complete, auth)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(bool complete, AuthState auth) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.sms_outlined, size: 56, color: Colors.white),
      const SizedBox(height: 12),
      const Text(
        'Verify OTP',
        style: TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.bold,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Enter the 6-digit code sent to\n${auth.destination.isEmpty ? 'your account' : auth.destination}',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white70),
      ),
      const SizedBox(height: 28),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(_len, (i) => _box(i)),
      ),
      const SizedBox(height: 28),
      PrimaryButton(
        text: 'Verify',
        onPressed: complete ? _verify : null,
        isLoading: auth.isLoading,
      ),
      const SizedBox(height: 12),
      _left > 0
          ? Text(
              'Resend code in 00:${_left.toString().padLeft(2, '0')}',
              style: const TextStyle(color: Colors.white70),
            )
          : TextButton(
              onPressed: auth.isLoading
                  ? null
                  : () {
                      for (final c in _controllers) {
                        c.clear();
                      }
                      _nodes[0].requestFocus();
                      ref.read(authProvider.notifier).resendOtp();
                    },
              child: auth.isLoading
                  ? const Shimmer(child: _ResendLabel())
                  : const _ResendLabel(),
            ),
    ],
  );

  Widget _box(int i) {
    return SizedBox(
      width: 40,
      height: 56,
      // Watches for backspace; [Focus] owns and disposes its own node.
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, e) {
          if (e is KeyDownEvent &&
              e.logicalKey == LogicalKeyboardKey.backspace &&
              _controllers[i].text.isEmpty &&
              i > 0) {
            _controllers[i - 1].clear();
            _nodes[i - 1].requestFocus();
            setState(() {});
          }
          return KeyEventResult.ignored;
        },
        child: TextField(
          controller: _controllers[i],
          focusNode: _nodes[i],
          textAlign: TextAlign.center,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            _replaceDigit(i),
          ],
          style: const TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.bold,
          ),
          cursorColor: Colors.white,
          onChanged: (v) => _onChanged(i, v),
          decoration: InputDecoration(
            counterText: '',
            contentPadding: EdgeInsets.zero,
            filled: true,
            fillColor: Colors.white.withValues(alpha: 0.1),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.white24),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Colors.white, width: 1.8),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResendLabel extends StatelessWidget {
  const _ResendLabel();

  @override
  Widget build(BuildContext context) => const Text(
    'Resend OTP',
    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
  );
}
