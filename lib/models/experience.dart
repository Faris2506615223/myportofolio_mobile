import 'package:json_annotation/json_annotation.dart';

part 'experience.g.dart';

/// Pilihan dan nilai kategori mengikuti Experience.EXPERIENCE_CHOICES di Django.
@JsonEnum(valueField: 'value')
enum ExperienceCategory {
  internship('internship', 'Internship'),
  research('research', 'Research'),
  volunteer('volunteer', 'Volunteer'),
  partTime('part-time', 'Part-Time'),
  fullTime('full-time', 'Full-Time'),
  freelance('freelance', 'Freelance');

  final String value;
  final String label;

  const ExperienceCategory(this.value, this.label);
}

/// Experience yang disinkronkan dengan endpoint DRF `/api/v1/experiences/`.
///
/// Hanya `title`, `description`, `category`, dan `thumbnail` yang dikirim saat
/// POST. Field lain ditetapkan atau dihitung server sehingga dikecualikan dari
/// `toJson()` dengan `includeToJson: false`.
@JsonSerializable(fieldRename: FieldRename.snake)
class Experience {
  static const titleMaxLength = 255;
  static const thumbnailMaxLength = 200;

  const Experience({
    required this.title,
    required this.description,
    required this.category,
    this.thumbnail = '',
    this.id,
    this.categoryDisplay = '',
    this.startedAt,
    this.endedAt,
    this.isOngoing = false,
    this.starCount = 0,
    this.starredByNames = '',
  });

  factory Experience.fromJson(Map<String, dynamic> json) =>
      _$ExperienceFromJson(json);

  @JsonKey(includeToJson: false)
  final String? id;
  final String title;
  final String description;
  final ExperienceCategory category;

  /// Server dapat mengirim `null` atau string kosong untuk thumbnail opsional.
  @JsonKey(defaultValue: '')
  final String thumbnail;

  @JsonKey(includeToJson: false, defaultValue: '')
  final String categoryDisplay;
  @JsonKey(includeToJson: false)
  final DateTime? startedAt;
  @JsonKey(includeToJson: false)
  final DateTime? endedAt;
  @JsonKey(includeToJson: false, defaultValue: false)
  final bool isOngoing;
  @JsonKey(includeToJson: false, defaultValue: 0)
  final int starCount;
  @JsonKey(includeToJson: false, defaultValue: '')
  final String starredByNames;

  /// Label kategori dari server, atau label lokal jika server tidak mengirim.
  String get categoryLabel =>
      categoryDisplay.isEmpty ? category.label : categoryDisplay;

  Map<String, dynamic> toJson() => _$ExperienceToJson(this);
}
