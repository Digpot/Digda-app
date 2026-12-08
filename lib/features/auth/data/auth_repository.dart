import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../models/auth_models.dart';
import 'social_auth_service.dart';

/// 1번 도메인(Auth) 의 6개 엔드포인트를 래핑한다.
class AuthRepository {
  AuthRepository({required ApiClient apiClient, required SocialAuthService socialAuth})
      : _api = apiClient,
        _social = socialAuth;

  final ApiClient _api;
  final SocialAuthService _social;

  /// 1-1. 소셜 로그인 → JWT 발급 + 보안 저장소에 저장.
  Future<LoginResult> signInWith(SocialProvider provider) async {
    final cred = await _social.sign(provider);
    final res = await _api.post<Map<String, dynamic>>(
      '/auth/login',
      body: {
        'provider': cred.provider.key,
        'accessToken': cred.accessToken,
        if (cred.idToken != null) 'idToken': cred.idToken,
      },
      options: Options(extra: {'skipAuth': true}),
    );
    final result = LoginResult.fromJson(res.data!);
    await _api.setSession(
      accessToken: result.accessToken,
      refreshToken: result.refreshToken,
    );
    return result;
  }

  /// 1-2. 약관 동의 (신규 가입자).
  Future<void> agreeTerms(TermsAgreement agreement) async {
    await _api.post<void>('/auth/terms', body: agreement.toJson());
  }

  /// 1-5. 로그아웃 + 로컬 토큰 정리.
  Future<void> signOut({SocialProvider? provider}) async {
    try {
      await _api.post<void>('/auth/logout');
    } finally {
      if (provider != null) {
        try {
          await _social.signOut(provider);
        } catch (_) {}
      }
      await _api.clearSession();
    }
  }

  /// 1-6. 회원 탈퇴.
  Future<void> deleteAccount() async {
    await _api.delete<void>('/auth/account');
    await _api.clearSession();
  }
}

