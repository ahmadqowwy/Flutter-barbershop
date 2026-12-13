class OwnerAccount {
  const OwnerAccount({
    required this.userId,
    required this.email,
    required this.role,
    required this.ownerId,
    required this.name,
    required this.phone,
  });

  factory OwnerAccount.fromAuthData(Map<String, dynamic> json) {
    final user = _requiredObject(json['user'], 'user');
    final owner = _requiredObject(json['owner'], 'owner');

    return OwnerAccount(
      userId: _requiredInt(user, 'user_id'),
      email: _requiredString(user, 'email'),
      role: _requiredString(user, 'role'),
      ownerId: _requiredInt(owner, 'owner_id'),
      name: _optionalString(owner, 'nama_owners'),
      phone: _optionalString(owner, 'phone'),
    );
  }

  factory OwnerAccount.fromMeData(Map<String, dynamic> json) {
    final owner = _requiredObject(json['owner'], 'owner');

    return OwnerAccount(
      userId: _requiredInt(json, 'user_id'),
      email: _requiredString(json, 'email'),
      role: _requiredString(json, 'role'),
      ownerId: _requiredInt(owner, 'owner_id'),
      name: _optionalString(owner, 'nama_owners'),
      phone: _optionalString(owner, 'phone'),
    );
  }

  final int userId;
  final String email;
  final String role;
  final int ownerId;
  final String? name;
  final String? phone;

  OwnerAccount withProfile({required String name, required String phone}) {
    return OwnerAccount(
      userId: userId,
      email: email,
      role: role,
      ownerId: ownerId,
      name: name,
      phone: phone,
    );
  }
}

class OwnerProfile {
  const OwnerProfile({
    required this.ownerId,
    required this.name,
    required this.phone,
  });

  factory OwnerProfile.fromJson(Map<String, dynamic> json) {
    return OwnerProfile(
      ownerId: _requiredInt(json, 'owner_id'),
      name: _requiredString(json, 'nama_owners'),
      phone: _requiredString(json, 'phone'),
    );
  }

  final int ownerId;
  final String name;
  final String phone;
}

class OwnerBarbershop {
  const OwnerBarbershop({
    required this.id,
    required this.name,
    required this.description,
    required this.city,
    required this.province,
    required this.openTime,
    required this.closeTime,
  });

  factory OwnerBarbershop.fromJson(Map<String, dynamic> json) {
    final location = json['location'];
    final locationData = location == null
        ? const <String, dynamic>{}
        : _requiredObject(location, 'location');

    return OwnerBarbershop(
      id: _requiredInt(json, 'go_barbershop_id'),
      name: _requiredString(json, 'barbershop_name'),
      description: _optionalString(json, 'description'),
      city: _optionalString(locationData, 'city'),
      province: _optionalString(locationData, 'province'),
      openTime: _optionalString(json, 'open_time'),
      closeTime: _optionalString(json, 'close_time'),
    );
  }

  final int id;
  final String name;
  final String? description;
  final String? city;
  final String? province;
  final String? openTime;
  final String? closeTime;
}

class OwnerSession {
  const OwnerSession({
    required this.accessToken,
    required this.tokenType,
    required this.account,
    this.expiresIn,
  });

  factory OwnerSession.fromAuthData(Map<String, dynamic> json) {
    if (json.containsKey('token')) {
      throw const FormatException(
        'Gateway mengirim token Laravel, bukan token gateway.',
      );
    }

    final accessToken = _requiredString(json, 'access_token');
    final expiresIn = json['expires_in'];
    if (expiresIn != null && expiresIn is! num) {
      throw const FormatException('Masa berlaku token tidak valid.');
    }

    return OwnerSession(
      accessToken: accessToken,
      tokenType: _requiredString(json, 'token_type'),
      expiresIn: expiresIn?.toInt(),
      account: OwnerAccount.fromAuthData(json),
    );
  }

  final String accessToken;
  final String tokenType;
  final int? expiresIn;
  final OwnerAccount account;

  OwnerSession withAccount(OwnerAccount account) {
    return OwnerSession(
      accessToken: accessToken,
      tokenType: tokenType,
      expiresIn: expiresIn,
      account: account,
    );
  }
}

Map<String, dynamic> _requiredObject(Object? value, String field) {
  if (value is Map<String, dynamic>) {
    return value;
  }
  throw FormatException('$field memiliki format tidak valid.');
}

int _requiredInt(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value is num && value.isFinite && value.toInt() == value) {
    return value.toInt();
  }
  throw FormatException('$field memiliki format tidak valid.');
}

String _requiredString(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value is String && value.isNotEmpty) {
    return value;
  }
  throw FormatException('$field memiliki format tidak valid.');
}

String? _optionalString(Map<String, dynamic> json, String field) {
  final value = json[field];
  if (value == null) {
    return null;
  }
  if (value is String) {
    return value;
  }
  throw FormatException('$field memiliki format tidak valid.');
}
