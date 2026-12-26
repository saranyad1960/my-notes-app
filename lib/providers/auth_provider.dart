import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/auth_api.dart';
import 'session_provider.dart';

enum AuthStatus { idle, loading, otpSent, verified, failure }

class AuthState {
  final AuthStatus status;

  /// Phone number the OTP was sent to.
  final String destination;

  /// Error text for [AuthStatus.failure].
  final String? error;

  /// Success text the user must see, e.g. "OTP sent to ...".
  final String? message;

  /// OTP returned by the backend, shown with [message].
  final String? devOtp;

  const AuthState({
    this.status = AuthStatus.idle,
    this.destination = '',
    this.error,
    this.message,
    this.devOtp,
  });

  bool get isLoading => status == AuthStatus.loading;
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() => const AuthState();

  AuthApi get _api => ref.read(authApiProvider);

  /// Runs [action] with loading state; any failure becomes [AuthStatus.failure].
  Future<void> _run(String dest, Future<AuthState> Function() action) async {
    state = AuthState(status: AuthStatus.loading, destination: dest);
    try {
      state = await action();
    } on ApiException catch (e) {
      state = AuthState(
        status: AuthStatus.failure,
        destination: dest,
        error: e.message,
      );
    } catch (_) {
      state = AuthState(
        status: AuthStatus.failure,
        destination: dest,
        error: 'Something went wrong. Please try again.',
      );
    }
  }

  AuthState _otpSent(OtpSent sent) => AuthState(
    status: AuthStatus.otpSent,
    destination: sent.destination,
    message: sent.message,
    devOtp: sent.devOtp,
  );

  Future<void> login(String phone) =>
      _run(phone, () async => _otpSent(await _api.login(phone)));

  Future<void> signup({
    required String name,
    required String email,
    required String phone,
  }) => _run(
    phone,
    () async =>
        _otpSent(await _api.signup(name: name, email: email, phone: phone)),
  );

  Future<void> verifyOtp(String code) {
    final dest = state.destination;
    return _run(dest, () async {
      final tokens = await _api.verifyOtp(dest, code);
      await ref.read(sessionProvider.notifier).start(tokens);
      return AuthState(status: AuthStatus.verified, destination: dest);
    });
  }

  Future<void> resendOtp() {
    final dest = state.destination;
    return _run(dest, () async => _otpSent(await _api.resendOtp(dest)));
  }

  void reset() => state = const AuthState();
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
