import 'dart:convert';
import 'dart:ui';

enum OverlayItemType {
  highlight,
  underline,
  strikethrough,
  note,
  freehand,
  rectangle,
  ellipse,
  line,
  arrow,
  polygon,
  textBox,
  textEdit,
  stamp,
  imageStamp,
  image,
  watermark,
  headerFooter,
  bates,
  signature,
  signHere,
  callout,
}

enum WatermarkScope { all, odd, even, range }

enum WatermarkVisibility { displayOnly, printOnly, both }

enum BatesPosition {
  topLeft,
  topCenter,
  topRight,
  middleLeft,
  middleCenter,
  middleRight,
  bottomLeft,
  bottomCenter,
  bottomRight,
}

class OverlayItem {
  OverlayItem({
    required this.id,
    required this.type,
    required this.pageIndex,
    required this.bounds,
    this.author = '',
    DateTime? createdAt,
    this.rotation = 0,
    this.opacity = 1.0,
    this.zIndex = 0,
    this.color = 0xFFFFFF00,
    this.strokeWidth = 2.0,
    this.text,
    this.fontFamily = 'Segoe UI',
    this.fontSize = 12.0,
    this.bold = false,
    this.italic = false,
    this.points = const [],
    this.imagePath,
    this.imageBytesBase64,
    this.stampId,
    this.stampTemplate,
    this.resolved = false,
    this.replies = const [],
    this.whiteOut = false,
    this.originalText,
    this.watermarkScope = WatermarkScope.all,
    this.watermarkVisibility = WatermarkVisibility.both,
    this.pageRangeStart,
    this.pageRangeEnd,
    this.headerText,
    this.footerText,
    this.headerAlign = TextAlign.center,
    this.footerAlign = TextAlign.center,
    this.batesPrefix = '',
    this.batesSuffix = '',
    this.batesNumber = 1,
    this.batesDigits = 6,
    this.batesPosition = BatesPosition.bottomRight,
    this.formFieldName,
    this.formFieldValue,
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final OverlayItemType type;
  final int pageIndex;
  Rect bounds;
  final String author;
  final DateTime createdAt;
  double rotation;
  double opacity;
  int zIndex;
  int color;
  double strokeWidth;
  String? text;
  String fontFamily;
  double fontSize;
  bool bold;
  bool italic;
  List<Offset> points;
  String? imagePath;
  String? imageBytesBase64;
  String? stampId;
  String? stampTemplate;
  bool resolved;
  List<CommentReply> replies;
  bool whiteOut;
  String? originalText;
  WatermarkScope watermarkScope;
  WatermarkVisibility watermarkVisibility;
  int? pageRangeStart;
  int? pageRangeEnd;
  String? headerText;
  String? footerText;
  TextAlign headerAlign;
  TextAlign footerAlign;
  String batesPrefix;
  String batesSuffix;
  int batesNumber;
  int batesDigits;
  BatesPosition batesPosition;
  String? formFieldName;
  String? formFieldValue;

  bool get isComment =>
      type == OverlayItemType.note ||
      type == OverlayItemType.highlight ||
      type == OverlayItemType.underline ||
      type == OverlayItemType.strikethrough ||
      type == OverlayItemType.callout;

  OverlayItem copyWith({
    int? pageIndex,
    Rect? bounds,
    double? rotation,
    double? opacity,
    int? zIndex,
    int? color,
    double? strokeWidth,
    String? text,
    String? originalText,
    String? fontFamily,
    double? fontSize,
    bool? bold,
    bool? italic,
    List<Offset>? points,
    String? imagePath,
    String? imageBytesBase64,
    bool? resolved,
    List<CommentReply>? replies,
  }) {
    return OverlayItem(
      id: id,
      type: type,
      pageIndex: pageIndex ?? this.pageIndex,
      bounds: bounds ?? this.bounds,
      author: author,
      createdAt: createdAt,
      rotation: rotation ?? this.rotation,
      opacity: opacity ?? this.opacity,
      zIndex: zIndex ?? this.zIndex,
      color: color ?? this.color,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      text: text ?? this.text,
      fontFamily: fontFamily ?? this.fontFamily,
      fontSize: fontSize ?? this.fontSize,
      bold: bold ?? this.bold,
      italic: italic ?? this.italic,
      points: points ?? List.from(this.points),
      imagePath: imagePath ?? this.imagePath,
      imageBytesBase64: imageBytesBase64 ?? this.imageBytesBase64,
      stampId: stampId,
      stampTemplate: stampTemplate,
      resolved: resolved ?? this.resolved,
      replies: replies ?? List.from(this.replies),
      whiteOut: whiteOut,
      originalText: originalText ?? this.originalText,
      watermarkScope: watermarkScope,
      watermarkVisibility: watermarkVisibility,
      pageRangeStart: pageRangeStart,
      pageRangeEnd: pageRangeEnd,
      headerText: headerText,
      footerText: footerText,
      headerAlign: headerAlign,
      footerAlign: footerAlign,
      batesPrefix: batesPrefix,
      batesSuffix: batesSuffix,
      batesNumber: batesNumber,
      batesDigits: batesDigits,
      batesPosition: batesPosition,
      formFieldName: formFieldName,
      formFieldValue: formFieldValue,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'pageIndex': pageIndex,
        'bounds': [
          bounds.left,
          bounds.top,
          bounds.right,
          bounds.bottom,
        ],
        'author': author,
        'createdAt': createdAt.toIso8601String(),
        'rotation': rotation,
        'opacity': opacity,
        'zIndex': zIndex,
        'color': color,
        'strokeWidth': strokeWidth,
        'text': text,
        'fontFamily': fontFamily,
        'fontSize': fontSize,
        'bold': bold,
        'italic': italic,
        'points': points.map((p) => [p.dx, p.dy]).toList(),
        'imagePath': imagePath,
        'imageBytesBase64': imageBytesBase64,
        'stampId': stampId,
        'stampTemplate': stampTemplate,
        'resolved': resolved,
        'replies': replies.map((r) => r.toJson()).toList(),
        'whiteOut': whiteOut,
        'originalText': originalText,
        'watermarkScope': watermarkScope.name,
        'watermarkVisibility': watermarkVisibility.name,
        'pageRangeStart': pageRangeStart,
        'pageRangeEnd': pageRangeEnd,
        'headerText': headerText,
        'footerText': footerText,
        'headerAlign': headerAlign.name,
        'footerAlign': footerAlign.name,
        'batesPrefix': batesPrefix,
        'batesSuffix': batesSuffix,
        'batesNumber': batesNumber,
        'batesDigits': batesDigits,
        'batesPosition': batesPosition.name,
        'formFieldName': formFieldName,
        'formFieldValue': formFieldValue,
      };

  factory OverlayItem.fromJson(Map<String, dynamic> json) {
    final boundsList = (json['bounds'] as List).cast<num>();
    return OverlayItem(
      id: json['id'] as String,
      type: OverlayItemType.values.byName(json['type'] as String),
      pageIndex: json['pageIndex'] as int,
      bounds: Rect.fromLTRB(
        boundsList[0].toDouble(),
        boundsList[1].toDouble(),
        boundsList[2].toDouble(),
        boundsList[3].toDouble(),
      ),
      author: json['author'] as String? ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
      rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
      opacity: (json['opacity'] as num?)?.toDouble() ?? 1,
      zIndex: json['zIndex'] as int? ?? 0,
      color: json['color'] as int? ?? 0xFFFFFF00,
      strokeWidth: (json['strokeWidth'] as num?)?.toDouble() ?? 2,
      text: json['text'] as String?,
      fontFamily: json['fontFamily'] as String? ?? 'Segoe UI',
      fontSize: (json['fontSize'] as num?)?.toDouble() ?? 12,
      bold: json['bold'] as bool? ?? false,
      italic: json['italic'] as bool? ?? false,
      points: ((json['points'] as List?) ?? [])
          .map((p) => Offset(
                (p[0] as num).toDouble(),
                (p[1] as num).toDouble(),
              ))
          .toList(),
      imagePath: json['imagePath'] as String?,
      imageBytesBase64: json['imageBytesBase64'] as String?,
      stampId: json['stampId'] as String?,
      stampTemplate: json['stampTemplate'] as String?,
      resolved: json['resolved'] as bool? ?? false,
      replies: ((json['replies'] as List?) ?? [])
          .map((r) => CommentReply.fromJson(r as Map<String, dynamic>))
          .toList(),
      whiteOut: json['whiteOut'] as bool? ?? false,
      originalText: json['originalText'] as String?,
      watermarkScope: WatermarkScope.values
          .byName(json['watermarkScope'] as String? ?? 'all'),
      watermarkVisibility: WatermarkVisibility.values
          .byName(json['watermarkVisibility'] as String? ?? 'both'),
      pageRangeStart: json['pageRangeStart'] as int?,
      pageRangeEnd: json['pageRangeEnd'] as int?,
      headerText: json['headerText'] as String?,
      footerText: json['footerText'] as String?,
      headerAlign:
          TextAlign.values.byName(json['headerAlign'] as String? ?? 'center'),
      footerAlign:
          TextAlign.values.byName(json['footerAlign'] as String? ?? 'center'),
      batesPrefix: json['batesPrefix'] as String? ?? '',
      batesSuffix: json['batesSuffix'] as String? ?? '',
      batesNumber: json['batesNumber'] as int? ?? 1,
      batesDigits: json['batesDigits'] as int? ?? 6,
      batesPosition: BatesPosition.values
          .byName(json['batesPosition'] as String? ?? 'bottomRight'),
      formFieldName: json['formFieldName'] as String?,
      formFieldValue: json['formFieldValue'] as String?,
    );
  }
}

class CommentReply {
  CommentReply({
    required this.author,
    required this.text,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  final String author;
  final String text;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'author': author,
        'text': text,
        'createdAt': createdAt.toIso8601String(),
      };

  factory CommentReply.fromJson(Map<String, dynamic> json) => CommentReply(
        author: json['author'] as String,
        text: json['text'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class OverlayDocument {
  OverlayDocument({List<OverlayItem>? items, this.documentTitle = ''})
      : items = items ?? [];

  final List<OverlayItem> items;
  String documentTitle;

  List<OverlayItem> itemsForPage(int pageIndex) =>
      items.where((i) => i.pageIndex == pageIndex).toList()
        ..sort((a, b) => a.zIndex.compareTo(b.zIndex));

  List<OverlayItem> get comments =>
      items.where((i) => i.isComment || i.type == OverlayItemType.note).toList();

  OverlayDocument copyWith({List<OverlayItem>? items, String? documentTitle}) {
    return OverlayDocument(
      items: items ?? List.from(this.items),
      documentTitle: documentTitle ?? this.documentTitle,
    );
  }

  Map<String, dynamic> toJson() => {
        'documentTitle': documentTitle,
        'items': items.map((i) => i.toJson()).toList(),
      };

  factory OverlayDocument.fromJson(Map<String, dynamic> json) => OverlayDocument(
        documentTitle: json['documentTitle'] as String? ?? '',
        items: ((json['items'] as List?) ?? [])
            .map((i) => OverlayItem.fromJson(i as Map<String, dynamic>))
            .toList(),
      );

  String toJsonString() => jsonEncode(toJson());

  factory OverlayDocument.fromJsonString(String source) =>
      OverlayDocument.fromJson(jsonDecode(source) as Map<String, dynamic>);
}
