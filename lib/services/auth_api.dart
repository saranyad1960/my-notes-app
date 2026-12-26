import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'api_client.dart';
import 'token_storage.dart';

export 'api_client.dart' show ApiException;

/// Result of an endpoint that sends an OTP.
class OtpSent {
  final String destination;
  final String message;

  /// OTP echoed by the backend (`dev_otp`), when present.
  final String? devOtp;
  const OtpSent(this.destination, this.message, this.devOtp);
}

/// Logged-in user returned by `/me/`.
class AuthUser {
  final String name;
  final String email;
  final String phone;
  const AuthUser(this.name, this.email, this.phone);

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    json['name'] as String,
    json['email'] as String,
    json['phone'] as String,
  );
}

/// Client for the `app-backend` auth endpoints (`/api/auth/`).
class AuthApi {
  AuthApi(http.Client client) : _api = ApiClient(client);

  final ApiClient _api;

  Future<OtpSent> login(String phone) async =>
      _otpSent(await _post('login/', {'phone': phone}));

  Future<OtpSent> signup({
    required String name,
    required String email,
    required String phone,
  }) async => _otpSent(
    await _post('signup/', {'name': name, 'email': email, 'phone': phone}),
  );

  /// Returns the tokens issued after a successful verification.
  Future<AuthTokens> verifyOtp(String destination, String code) async =>
      AuthTokens.fromJson(
        await _post('verify-otp/', {'destination': destination, 'code': code}),
      );

  /// Exchanges a refresh token for a new pair; the old one stops working.
  Future<AuthTokens> refresh(String refreshToken) async => AuthTokens.fromJson(
    await _post('token/refresh/', {'refresh': refreshToken}),
  );

  Future<AuthUser> me(String token) async =>
      AuthUser.fromJson(await _api.send('GET', 'auth/me/', token: token));

  Future<void> updateMe(
    String token, {
    required String name,
    required String email,
  }) => _api.send(
    'PATCH',
    'auth/me/',
    body: {'name': name, 'email': email},
    token: token,
  );

  /// Revokes the refresh token so it can't be used again.
  Future<void> logout(String refreshToken) =>
      _post('logout/', {'refresh': refreshToken});

  Future<OtpSent> resendOtp(String destination) async =>
      _otpSent(await _post('resend-otp/', {'destination': destination}));

  OtpSent _otpSent(Map<String, dynamic> body) => OtpSent(
    body['destination'] as String,
    body['message'] as String,
    body['dev_otp']?.toString(),
  );

  Future<Map<String, dynamic>> _post(String path, Map<String, String> body) =>
      _api.send('POST', 'auth/$path', body: body);
}

final authApiProvider = Provider<AuthApi>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return AuthApi(client);
});
