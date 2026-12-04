import 'template_font.dart';
import 'package:flutter/material.dart';

import 'package:flutter_application/app/theme/app_palette.dart';

/// The Theme model of the spec: a named bundle of colors, typography,
/// spacing, radius and lock screen style. It holds no user data.
class AppThemeData {
  const AppThemeData({
    required this.id,
    required this.name,
    required this.primary,
    this.font,
    this.typography = typographyClean,
    this.spacing = 12,
    this.radius = 18,
    this.lockScreenStyle = lockStyleGradient,
    this.builtIn = false,
    // A3: index into AppColors.accentSurfaces (0–4); null = theme gradient.
    this.homeColumns,
    this.backgroundPhoto,
    this.backgroundSwatch,
    // A1: per-widget accent index override; null means widget uses theme default.
    // Key = WidgetType constant (e.g. 'todo'), value = index 0–5.
    this.widgetColors = const {},
    // A2: pet emoji/asset key (e.g. 'cat_orange'); null = no pet.
    this.petType,
    this.petWidget = 'todo',
    // A2: 'edge' (sits on top border) or 'corner' (inside widget corner).
    this.petPlacement = petPlacementEdge,
  });

  factory AppThemeData.fromJson(Map<String, dynamic> json) {
    final colors = (json['colors'] as Map?) ?? const {};

    // A1: widgetColors — tương thích ngược, nếu key không có thì là {}
    final rawWidgetColors = json['widgetColors'] as Map?;
    final widgetColors = rawWidgetColors == null
        ? const <String, int>{}
        : {
            for (final e in rawWidgetColors.entries)
              e.key as String: e.value as int,
          };

    return AppThemeData(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Custom',
      primary: Color((colors['primary'] as int?) ?? 0xFF6D66D9),
      font: switch (json['font']) {
        {'name': String name, 'data': String data} => TemplateFont(name, data),
        _ => null,
      },
      typography: json['typography'] as String? ?? typographyClean,
      spacing: (json['spacing'] as num?)?.toDouble() ?? 12,
      radius: (json['radius'] as num?)?.toDouble() ?? 18,
      lockScreenStyle: json['lockScreenStyle'] as String? ?? lockStyleGradient,
      // A3: tương thích ngược — null nếu key vắng mặt
      homeColumns: json['homeColumns'] as int?,
      backgroundPhoto: json['backgroundPhoto'] as String?,
      backgroundSwatch: json['backgroundSwatch'] as int?,
      // A1
      widgetColors: widgetColors,
      // A2: tương thích ngược — null / default nếu key vắng mặt
      petWidget: json['petWidget'] as String? ?? 'todo',
      petType: json['petType'] as String?,
      petPlacement: json['petPlacement'] as String? ?? petPlacementEdge,
    );
  }

  static const typographyClean = 'Inter · Clean';
  static const typographyBold = 'Inter · Bold';
  static const typographyAiry = 'Inter · Airy';
  static const typographies = [typographyClean, typographyBold, typographyAiry];

  static const lockStyleGradient = 'gradient';
  static const lockStylePlain = 'plain';

  /// A2: pet placement constants.
  static const petPlacementEdge = 'edge';
  static const petPlacementCorner = 'corner';
  static const petPlacements = [petPlacementEdge, petPlacementCorner];

  /// A2: built-in pet keys.  First entry = default orange cat.
  /// 'none' is treated as "no pet".
  static const petNone = 'none';
  static const petKeys = [
    'cat_orange',
    'cat_sleeping',
    'cat_white',
    'cat_pink',
    'cat_black',
  ];
  final String id;
  final String name;

  /// Seed of the color set; the rest of the palette is derived from it.
  final Color primary;
  final String typography;
  final TemplateFont? font;

  /// Inner padding of cards.
  final double spacing;

  /// Corner radius of cards.
  final double radius;
  final String lockScreenStyle;
  final bool builtIn;

  /// A3: index of `AppColors.accentSurfaces` used as app background swatch.
  /// null means use the default theme gradient / `Wallpaper.theme`.
  final int? homeColumns;
  final String? backgroundPhoto;
  final int? backgroundSwatch;

  /// A1: accent color index (0–4 of `AppColors.accents`) per widget type.
  /// Widgets not in this map inherit the theme primary.
  final Map<String, int> widgetColors;

  /// A2: key into [petKeys]; null or [petNone] = no pet displayed.
  final String? petType;
  final String petWidget;

  /// A2: [petPlacementEdge] or [petPlacementCorner].
  final String petPlacement;

  bool get hasPet => petType != null && petType != petNone;

  AppThemeData copyWith({
    String? id,
    String? name,
    Color? primary,
    String? typography,
    double? spacing,
    double? radius,
    String? lockScreenStyle,
    Object? backgroundSwatch = _sentinel,
    Map<String, int>? widgetColors,
    String? petWidget,
    Object? petType = _sentinel,
    String? petPlacement,
  }) {
    return AppThemeData(
      id: id ?? this.id,
      name: name ?? this.name,
      primary: primary ?? this.primary,
      font: typography == null ? font : null,
      typography: typography ?? this.typography,
      spacing: spacing ?? this.spacing,
      radius: radius ?? this.radius,
      lockScreenStyle: lockScreenStyle ?? this.lockScreenStyle,
      builtIn: builtIn,
      homeColumns: homeColumns,
      backgroundPhoto: backgroundPhoto,
      backgroundSwatch: identical(backgroundSwatch, _sentinel)
          ? this.backgroundSwatch
          : backgroundSwatch as int?,
      widgetColors: widgetColors ?? this.widgetColors,
      petWidget: petWidget ?? this.petWidget,
      petType: identical(petType, _sentinel)
          ? this.petType
          : petType as String?,
      petPlacement: petPlacement ?? this.petPlacement,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'colors': {'primary': primary.toARGB32()},
    if (font != null) 'font': font!.toJson(),
    'typography': typography,
    'spacing': spacing,
    'radius': radius,
    'lockScreenStyle': lockScreenStyle,
    // A3: chỉ ghi khi có giá trị — data cũ thiếu key này vẫn load bình thường
    if (homeColumns != null) 'homeColumns': homeColumns,
    if (backgroundPhoto != null) 'backgroundPhoto': backgroundPhoto,
    if (backgroundSwatch != null) 'backgroundSwatch': backgroundSwatch,
    // A1: chỉ ghi khi không rỗng
    if (widgetColors.isNotEmpty) 'widgetColors': widgetColors,
    // A2: chỉ ghi khi có pet
    if (petType != null) 'petWidget': petWidget,
    if (petType != null) 'petType': petType,
    if (petPlacement != petPlacementEdge) 'petPlacement': petPlacement,
  };
}

/// Sentinel object dùng để phân biệt "không truyền" vs "truyền null"
/// trong [AppThemeData.copyWith].
const _sentinel = Object();

/// Themes shipped with the app. `pastel_minimal` is the default.
const builtInThemes = [
  AppThemeData(
    id: 'pastel_minimal',
    name: 'Pastel Minimal',
    primary: Color(0xFF6D66D9),
    builtIn: true,
  ),
  AppThemeData(
    id: 'pastel_blue',
    name: 'Pastel Blue',
    primary: Color(0xFF4F8FD9),
    builtIn: true,
  ),
  AppThemeData(
    id: 'pastel_green',
    name: 'Pastel Green',
    primary: Color(0xFF3F9B72),
    builtIn: true,
  ),
  AppThemeData(
    id: 'minimal_gray',
    name: 'Minimal Gray',
    primary: Color(0xFF4B5563),
    lockScreenStyle: AppThemeData.lockStylePlain,
    builtIn: true,
  ),
];

/// The theme currently applied to the app. Set through [apply]; read by
/// `AppColors`, `AppText` and the shared widgets.
abstract final class AppTheme {
  static AppThemeData _current = builtInThemes.first;
  static AppPalette _palette = AppPalette.build(
    primary: builtInThemes.first.primary,
    dark: false,
  );

  static AppThemeData get current => _current;
  static AppPalette get palette => _palette;

  /// Applies [theme]. [accent] and [typography] are the user's overrides from
  /// Settings → Appearance and win over the theme's own values.
  static void apply(
    AppThemeData theme, {
    bool dark = false,
    Color? accent,
    String? typography,
  }) {
    _current = theme.copyWith(primary: accent, typography: typography);
    _palette = AppPalette.build(primary: _current.primary, dark: dark);
  }
}
