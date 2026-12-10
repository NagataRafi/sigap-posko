enum UserRole {
  warga,
  validator,
  admin;

  String get label => switch (this) {
        UserRole.warga => 'Warga',
        UserRole.validator => 'Relawan Validator',
        UserRole.admin => 'Admin Posko',
      };
}

class ValidatorScopeItem {
  const ValidatorScopeItem({
    required this.regionCode,
    required this.regionName,
  });

  final String regionCode;
  final String regionName;
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.isActive = true,
    this.scopes = const <ValidatorScopeItem>[],
  });

  final String id;
  final String email;
  final String fullName;
  final UserRole role;
  final bool isActive;
  final List<ValidatorScopeItem> scopes;
}

class AuthSession {
  const AuthSession({
    required this.accessToken,
    required this.user,
  });

  final String accessToken;
  final UserProfile user;
}

enum ValidatorRequestStatus { pending, approved, rejected }

class ValidatorRequest {
  const ValidatorRequest({
    required this.id,
    required this.userId,
    required this.regionCode,
    required this.regionName,
    required this.organization,
    required this.documentProofUrl,
    required this.status,
    required this.createdAt,
    this.notes,
    this.rejectionReason,
  });

  final String id;
  final String userId;
  final String regionCode;
  final String regionName;
  final String organization;
  final String documentProofUrl;
  final ValidatorRequestStatus status;
  final DateTime createdAt;
  final String? notes;
  final String? rejectionReason;
}
