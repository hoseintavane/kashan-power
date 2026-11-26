import 'util.dart';

abstract class Rec {
  String get id;
  int get updatedAt;
  Map<String, dynamic> toJson();
}

class UserAccount implements Rec {
  @override
  final String id;
  String firstName;
  String lastName;
  String contact;
  String salt;
  String passHash;
  String role; // 'user' | 'admin'
  String themeId;
  bool reminderEnabled;
  int reminderDay; // Jalali day of month 1..29
  int reminderHour;
  int reminderMinute;
  final int createdAt;
  @override
  int updatedAt;

  UserAccount({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.contact,
    required this.salt,
    required this.passHash,
    this.role = 'user',
    this.themeId = 'green',
    this.reminderEnabled = false,
    this.reminderDay = 10,
    this.reminderHour = 9,
    this.reminderMinute = 0,
    int? createdAt,
    int? updatedAt,
  })  : createdAt = createdAt ?? nowMs(),
        updatedAt = updatedAt ?? nowMs();

  String get fullName => '$firstName $lastName';
  bool get isAdmin => role == 'admin';

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'firstName': firstName,
        'lastName': lastName,
        'contact': contact,
        'salt': salt,
        'passHash': passHash,
        'role': role,
        'themeId': themeId,
        'reminderEnabled': reminderEnabled,
        'reminderDay': reminderDay,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory UserAccount.fromJson(Map<String, dynamic> j) => UserAccount(
        id: j['id'] as String,
        firstName: j['firstName'] as String? ?? '',
        lastName: j['lastName'] as String? ?? '',
        contact: j['contact'] as String? ?? '',
        salt: j['salt'] as String? ?? '',
        passHash: j['passHash'] as String? ?? '',
        role: j['role'] as String? ?? 'user',
        themeId: j['themeId'] as String? ?? 'green',
        reminderEnabled: j['reminderEnabled'] as bool? ?? false,
        reminderDay: j['reminderDay'] as int? ?? 10,
        reminderHour: j['reminderHour'] as int? ?? 9,
        reminderMinute: j['reminderMinute'] as int? ?? 0,
        createdAt: j['createdAt'] as int?,
        updatedAt: j['updatedAt'] as int?,
      );
}

class Reading implements Rec {
  @override
  final String id;
  final String userId;
  String date; // yyyy-MM-dd (Gregorian)
  double kwh;
  @override
  int updatedAt;
  bool deleted;

  Reading({
    required this.id,
    required this.userId,
    required this.date,
    required this.kwh,
    int? updatedAt,
    this.deleted = false,
  }) : updatedAt = updatedAt ?? nowMs();

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'date': date,
        'kwh': kwh,
        'updatedAt': updatedAt,
        'deleted': deleted,
      };

  factory Reading.fromJson(Map<String, dynamic> j) => Reading(
        id: j['id'] as String,
        userId: j['userId'] as String? ?? '',
        date: j['date'] as String,
        kwh: (j['kwh'] as num).toDouble(),
        updatedAt: j['updatedAt'] as int?,
        deleted: j['deleted'] as bool? ?? false,
      );
}

class Challenge implements Rec {
  @override
  final String id;
  String title;
  String description;
  int points;
  bool active;
  @override
  int updatedAt;
  bool deleted;

  Challenge({
    required this.id,
    required this.title,
    required this.description,
    required this.points,
    this.active = true,
    int? updatedAt,
    this.deleted = false,
  }) : updatedAt = updatedAt ?? nowMs();

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'points': points,
        'active': active,
        'updatedAt': updatedAt,
        'deleted': deleted,
      };

  factory Challenge.fromJson(Map<String, dynamic> j) => Challenge(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        description: j['description'] as String? ?? '',
        points: j['points'] as int? ?? 0,
        active: j['active'] as bool? ?? true,
        updatedAt: j['updatedAt'] as int?,
        deleted: j['deleted'] as bool? ?? false,
      );
}

class Completion implements Rec {
  @override
  final String id;
  final String userId;
  final String challengeId;
  final String date;
  final int points;
  @override
  int updatedAt;
  bool deleted;

  Completion({
    required this.id,
    required this.userId,
    required this.challengeId,
    required this.date,
    required this.points,
    int? updatedAt,
    this.deleted = false,
  }) : updatedAt = updatedAt ?? nowMs();

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'challengeId': challengeId,
        'date': date,
        'points': points,
        'updatedAt': updatedAt,
        'deleted': deleted,
      };

  factory Completion.fromJson(Map<String, dynamic> j) => Completion(
        id: j['id'] as String,
        userId: j['userId'] as String? ?? '',
        challengeId: j['challengeId'] as String? ?? '',
        date: j['date'] as String? ?? '',
        points: j['points'] as int? ?? 0,
        updatedAt: j['updatedAt'] as int?,
        deleted: j['deleted'] as bool? ?? false,
      );
}

class Article implements Rec {
  @override
  final String id;
  String title;
  String category;
  String body;
  @override
  int updatedAt;
  bool deleted;

  Article({
    required this.id,
    required this.title,
    required this.category,
    required this.body,
    int? updatedAt,
    this.deleted = false,
  }) : updatedAt = updatedAt ?? nowMs();

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'body': body,
        'updatedAt': updatedAt,
        'deleted': deleted,
      };

  factory Article.fromJson(Map<String, dynamic> j) => Article(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        category: j['category'] as String? ?? '',
        body: j['body'] as String? ?? '',
        updatedAt: j['updatedAt'] as int?,
        deleted: j['deleted'] as bool? ?? false,
      );
}

class AlertMsg implements Rec {
  @override
  final String id;
  String title;
  String body;
  final int createdAt;
  @override
  int updatedAt;
  bool deleted;

  AlertMsg({
    required this.id,
    required this.title,
    required this.body,
    int? createdAt,
    int? updatedAt,
    this.deleted = false,
  })  : createdAt = createdAt ?? nowMs(),
        updatedAt = updatedAt ?? nowMs();

  @override
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'deleted': deleted,
      };

  factory AlertMsg.fromJson(Map<String, dynamic> j) => AlertMsg(
        id: j['id'] as String,
        title: j['title'] as String? ?? '',
        body: j['body'] as String? ?? '',
        createdAt: j['createdAt'] as int?,
        updatedAt: j['updatedAt'] as int?,
        deleted: j['deleted'] as bool? ?? false,
      );
}

class TariffTier {
  double from; // kWh, inclusive
  double? to; // kWh, null = unlimited
  double price; // per kWh in the unit chosen by admin (default toman)

  TariffTier({required this.from, this.to, required this.price});

  Map<String, dynamic> toJson() => {'from': from, 'to': to, 'price': price};

  factory TariffTier.fromJson(Map<String, dynamic> j) => TariffTier(
        from: (j['from'] as num).toDouble(),
        to: (j['to'] as num?)?.toDouble(),
        price: (j['price'] as num).toDouble(),
      );
}

class BillRow {
  final TariffTier tier;
  final double kwh;
  final double cost;
  BillRow(this.tier, this.kwh, this.cost);
}

class BillResult {
  final List<BillRow> rows;
  final double energy;
  final double tax;
  final double total;
  BillResult(this.rows, this.energy, this.tax, this.total);
}

class Tariff {
  List<TariffTier> tiers;
  double taxPercent;
  String source;
  String unit;
  int updatedAt;

  Tariff({
    List<TariffTier>? tiers,
    this.taxPercent = 0,
    this.source = '',
    this.unit = 'تومان',
    this.updatedAt = 0,
  }) : tiers = tiers ?? [];

  bool get isSet => tiers.isNotEmpty;

  Map<String, dynamic> toJson() => {
        'tiers': tiers.map((t) => t.toJson()).toList(),
        'taxPercent': taxPercent,
        'source': source,
        'unit': unit,
        'updatedAt': updatedAt,
      };

  factory Tariff.fromJson(Map<String, dynamic> j) => Tariff(
        tiers: ((j['tiers'] as List?) ?? [])
            .map((e) => TariffTier.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        taxPercent: (j['taxPercent'] as num?)?.toDouble() ?? 0,
        source: j['source'] as String? ?? '',
        unit: j['unit'] as String? ?? 'تومان',
        updatedAt: j['updatedAt'] as int? ?? 0,
      );

  BillResult? calculate(double kwh) {
    if (!isSet) return null;
    final rows = <BillRow>[];
    var energy = 0.0;
    for (final t in tiers) {
      if (kwh <= t.from) continue;
      final upper = t.to == null ? kwh : (kwh < t.to! ? kwh : t.to!);
      final used = upper - t.from;
      if (used <= 0) continue;
      final cost = used * t.price;
      rows.add(BillRow(t, used, cost));
      energy += cost;
    }
    final tax = energy * taxPercent / 100;
    return BillResult(rows, energy, tax, energy + tax);
  }
}

class ApiKey {
  final String id;
  String name;
  String value;
  bool active;

  ApiKey({required this.id, required this.name, required this.value, this.active = false});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'value': value, 'active': active};

  factory ApiKey.fromJson(Map<String, dynamic> j) => ApiKey(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        value: j['value'] as String? ?? '',
        active: j['active'] as bool? ?? false,
      );

  String get masked {
    if (value.length <= 6) return '••••••';
    return '${value.substring(0, 3)}••••••${value.substring(value.length - 3)}';
  }
}
