class UserOrganisation {
  final String id;
  final String name;
  final String type;
  final String verificationStatus;
  final String memberRole;

  const UserOrganisation({
    required this.id,
    required this.name,
    required this.type,
    required this.verificationStatus,
    required this.memberRole,
  });

  factory UserOrganisation.fromJson(Map<String, dynamic> json) {
    return UserOrganisation(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      type: json['type'] as String? ?? 'BUSINESS',
      verificationStatus: json['verificationStatus'] as String? ?? 'UNVERIFIED',
      memberRole: json['memberRole'] as String? ?? 'OWNER',
    );
  }
}

class WasteWiseUser {
  final String id;
  final String email;
  final String? phone;
  final String fullName;
  final String? avatarUrl;
  final String? bio;
  final String? producerSubType;
  final String status;
  final String primaryRole;
  final List<String> roles;
  final String preferredCurrency;
  final List<UserOrganisation> organisations;

  const WasteWiseUser({
    required this.id,
    required this.email,
    this.phone,
    required this.fullName,
    this.avatarUrl,
    this.bio,
    this.producerSubType,
    required this.status,
    required this.primaryRole,
    required this.roles,
    this.preferredCurrency = 'XAF',
    this.organisations = const [],
  });

  String get firstName => fullName.trim().split(' ').first;

  bool get isAdmin => roles.contains('ADMIN');
  bool get isCollector => primaryRole == 'COLLECTOR' || roles.contains('COLLECTOR');
  bool get isRecycler => primaryRole == 'RECYCLER' || roles.contains('RECYCLER');
  bool get isCompostProducer =>
      primaryRole == 'COMPOST_BIOGAS_PRODUCER' || roles.contains('COMPOST_BIOGAS_PRODUCER');
  bool get isBuyer => primaryRole == 'BUYER' || roles.contains('BUYER');
  bool get isCommunity => primaryRole == 'COMMUNITY_MEMBER';

  String get roleDisplayName {
    switch (primaryRole) {
      case 'WASTE_PRODUCER':
        return 'Waste Producer';
      case 'COLLECTOR':
        return 'Collector / Transporter';
      case 'RECYCLER':
        return 'Recycler / Manufacturer';
      case 'COMPOST_BIOGAS_PRODUCER':
        return 'Compost / Biogas Producer';
      case 'BUYER':
        return 'Buyer / Farmer / Artisan';
      case 'COMMUNITY_MEMBER':
        return 'Community Participant';
      case 'ADMIN':
        return 'Administrator';
      default:
        return primaryRole;
    }
  }

  factory WasteWiseUser.fromJson(Map<String, dynamic> json) {
    final rawRoles = (json['roles'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [];
    final orgs = (json['organisations'] as List<dynamic>?)
            ?.map((e) => UserOrganisation.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    return WasteWiseUser(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String?,
      fullName: json['fullName'] as String? ?? 'WasteWise Member',
      avatarUrl: json['avatarUrl'] as String?,
      bio: json['bio'] as String?,
      producerSubType: json['producerSubType'] as String?,
      status: json['status'] as String? ?? 'ACTIVE',
      primaryRole: (json['primaryRole'] as String?) ?? (rawRoles.isNotEmpty ? rawRoles.first : 'WASTE_PRODUCER'),
      roles: rawRoles,
      preferredCurrency: json['preferredCurrency'] as String? ?? 'XAF',
      organisations: orgs,
    );
  }
}
