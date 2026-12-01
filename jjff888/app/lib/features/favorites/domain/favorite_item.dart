import 'dart:convert';

class FavoriteItem {
  const FavoriteItem({
    required this.id,
    required this.title,
    required this.category,
    required this.route,
    this.description = '',
  });

  final String id;
  final String title;
  final String category;
  final String route;
  final String description;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'category': category,
        'route': route,
        'description': description,
      };

  factory FavoriteItem.fromJson(Map<String, Object?> json) {
    return FavoriteItem(
      id: json['id'] as String,
      title: json['title'] as String,
      category: json['category'] as String,
      route: json['route'] as String,
      description: (json['description'] as String?) ?? '',
    );
  }

  String encode() => jsonEncode(toJson());

  static List<FavoriteItem> decodeMany(List<String> values) {
    final items = <FavoriteItem>[];
    for (final value in values) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is Map<String, dynamic>) {
          items.add(FavoriteItem.fromJson(decoded));
        }
      } on FormatException {
        // Ignore a damaged record instead of preventing app startup.
      } on TypeError {
        // Ignore a record with an outdated or malformed schema.
      }
    }
    final unique = <String, FavoriteItem>{};
    for (final item in items) {
      unique[item.id] = item;
    }
    return unique.values.toList(growable: false);
  }
}
