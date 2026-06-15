enum StampCategory { dynamic, signHere, business, custom }

class StampDefinition {
  const StampDefinition({
    required this.id,
    required this.label,
    required this.category,
    this.template,
    this.color = 0xFFCC0000,
    this.imagePath,
    this.isCustom = false,
  });

  final String id;
  final String label;
  final StampCategory category;
  final String? template;
  final int color;
  final String? imagePath;
  final bool isCustom;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'category': category.name,
        'template': template,
        'color': color,
        'imagePath': imagePath,
        'isCustom': isCustom,
      };

  factory StampDefinition.fromJson(Map<String, dynamic> json) =>
      StampDefinition(
        id: json['id'] as String,
        label: json['label'] as String,
        category: StampCategory.values.byName(json['category'] as String),
        template: json['template'] as String?,
        color: json['color'] as int? ?? 0xFFCC0000,
        imagePath: json['imagePath'] as String?,
        isCustom: json['isCustom'] as bool? ?? false,
      );
}

const builtInStamps = <StampDefinition>[
  StampDefinition(
    id: 'approved',
    label: 'APPROVED',
    category: StampCategory.dynamic,
    template: 'APPROVED\n{userName}\n{date} {time}',
    color: 0xFF008000,
  ),
  StampDefinition(
    id: 'confidential',
    label: 'CONFIDENTIAL',
    category: StampCategory.dynamic,
    template: 'CONFIDENTIAL\n{userName}\n{date}',
    color: 0xFFCC0000,
  ),
  StampDefinition(
    id: 'received',
    label: 'RECEIVED',
    category: StampCategory.dynamic,
    template: 'RECEIVED\n{date} {time}',
    color: 0xFF0000CC,
  ),
  StampDefinition(
    id: 'reviewed',
    label: 'REVIEWED',
    category: StampCategory.dynamic,
    template: 'REVIEWED\n{userName}\n{date}',
    color: 0xFF0066CC,
  ),
  StampDefinition(
    id: 'revised',
    label: 'REVISED',
    category: StampCategory.dynamic,
    template: 'REVISED\n{date}',
    color: 0xFFCC6600,
  ),
  StampDefinition(
    id: 'sign_here',
    label: 'SIGN HERE',
    category: StampCategory.signHere,
    template: 'SIGN HERE',
    color: 0xFFCC0000,
  ),
  StampDefinition(
    id: 'initial_here',
    label: 'INITIAL HERE',
    category: StampCategory.signHere,
    template: 'INITIAL HERE',
    color: 0xFFCC0000,
  ),
  StampDefinition(
    id: 'witness_here',
    label: 'WITNESS HERE',
    category: StampCategory.signHere,
    template: 'WITNESS HERE',
    color: 0xFFCC0000,
  ),
  StampDefinition(
    id: 'draft',
    label: 'DRAFT',
    category: StampCategory.business,
    template: 'DRAFT',
    color: 0xFF666666,
  ),
  StampDefinition(
    id: 'final',
    label: 'FINAL',
    category: StampCategory.business,
    template: 'FINAL',
    color: 0xFF008000,
  ),
  StampDefinition(
    id: 'void',
    label: 'VOID',
    category: StampCategory.business,
    template: 'VOID',
    color: 0xFFCC0000,
  ),
  StampDefinition(
    id: 'not_approved',
    label: 'NOT APPROVED',
    category: StampCategory.business,
    template: 'NOT APPROVED',
    color: 0xFFCC0000,
  ),
  StampDefinition(
    id: 'for_comment',
    label: 'FOR COMMENT',
    category: StampCategory.business,
    template: 'FOR COMMENT',
    color: 0xFF0066CC,
  ),
];
