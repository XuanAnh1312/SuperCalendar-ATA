import 'package:file_picker/file_picker.dart';
import 'package:flutter_application/app/theme/template_font.dart';
import 'package:flutter_application/features/dashboard/presentation/widgets/widget_grid.dart';
import 'package:flutter_application/core/services/background_photo.dart';
import 'package:flutter_application/core/widgets/pixel_pet.dart';
import 'dart:ui' as ui;
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'package:flutter_application/app/routes/app_routes.dart';
import 'package:flutter_application/app/theme/app_colors.dart';
import 'package:flutter_application/app/theme/app_text.dart';
import 'package:flutter_application/app/theme/app_theme_data.dart';
import 'package:flutter_application/core/services/app_state.dart';
import 'package:flutter_application/core/widgets/app_widgets.dart';
import 'package:flutter_application/features/dashboard/domain/screen_layout.dart';
import 'package:flutter_application/features/dashboard/presentation/widgets/home_widgets.dart';
import 'package:flutter_application/features/settings_screen/presentation/screens/widget_style_screen.dart'
    show PillSwitch;
import 'package:flutter_application/features/vip/domain/template.dart';
import 'package:flutter_application/features/vip/presentation/screens/template_store_screen.dart';
import 'package:flutter_application/core/utils/strings.dart';

/// The VIP Theme Builder: style controls drive a live canvas, and the result
/// can be saved as a template, applied, and published to the store.
class TemplateStudioScreen extends StatefulWidget {
  const TemplateStudioScreen({super.key});

  @override
  State<TemplateStudioScreen> createState() => _TemplateStudioScreenState();
}

class _TemplateStudioScreenState extends State<TemplateStudioScreen> {
  // 0 = canvas, 1 = styles, 2 = presets (my templates).
  int _section = 0;

  // B4: sub-tab trong Styles: 0 = UI elements, 1 = Widget
  int _stylesTab = 0;

  // The draft being designed.
  // B1: màu tự do thay vì chỉ 5 dot cố định
  Color _pickedColor = AppColors.accents[0];
  int _size = 1;
  int _style = 0;
  TemplateFont? _font;
  String _typography = AppThemeData.typographyClean;
  String _name = 'My Calm Week';
  String _description = 'My own SuperCalendar look.';
  int _price = 0;

  // B3: nền app — null = theme gradient
  int? _backgroundSwatch;
  int _homeColumns = 1;
  String? _backgroundPhoto;

  Future<void> _choosePhoto() async {
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1440, maxHeight: 1920, imageQuality: 82);
      if (image == null) return;
      final bytes = await image.readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      try {
        final frame = await codec.getNextFrame();
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
      if (!mounted) return;
      setState(() => _backgroundPhoto = Uri.dataFromBytes(bytes, mimeType: image.mimeType ?? 'image/jpeg').toString());
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not open this image');
    }
  }

  // B4: per-widget color (widget type → index 0–5 vào _widgetSwatches)
  final Map<String, int> _widgetColorIndex = {};

  // B4: pet
  String? _petType;
  String _petWidget = WidgetType.todo;

  Future<void> _importPet() async {
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 192, maxHeight: 192);
      if (file == null) return;
      final codec = await ui.instantiateImageCodec(await file.readAsBytes(), targetWidth: 96);
      try {
        final frame = await codec.getNextFrame();
        try {
          final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
          if (png == null) throw const FormatException();
          final uri = Uri.dataFromBytes(png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes), mimeType: 'image/png');
          if (mounted) setState(() => _petType = uri.toString());
        } finally { frame.image.dispose(); }
      } finally { codec.dispose(); }
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not open this image');
    }
  }
  String _petPlacement = AppThemeData.petPlacementEdge;

  /// Template being edited; null while designing a new one.
  String? _editingId;

  static const _spacings = [10.0, 12.0, 14.0];
  static const _radii = [18.0, 16.0];
  static const _prices = [0, 9000, 19000, 29000];

  // B3: 5 pastel swatches cho nền app (index = AppColors.accentSurfaces)
  static const _bgSwatchCount = 5;

  // B4: 6 pastel swatches cho per-widget color
  // Dùng accentSurfaces[0..4] + note (vàng nhạt) = 6 màu
  List<Color> get _widgetSwatches => [
    ...AppColors.accentSurfaces,
    AppColors.note,
  ];

  Color get _accent => _pickedColor;

  AppThemeData get _draft => AppThemeData(
    id: 'draft',
    name: _name,
    primary: _accent,
    typography: _typography,
    font: _font,
    spacing: _spacings[_size],
    radius: _radii[_style],
    backgroundSwatch: _backgroundSwatch,
    homeColumns: _homeColumns,
    backgroundPhoto: _backgroundPhoto,
    widgetColors: Map.unmodifiable(_widgetColorIndex),
    petType: _petType,
    petWidget: _petWidget,
    petPlacement: _petPlacement,
  );

  void _load(Template template) {
    final theme = template.themeData;
    final size = _spacings.indexOf(theme.spacing);
    setState(() {
      _editingId = template.id;
      _name = template.name;
      _description = template.description;
      _price = template.price;
      _pickedColor = theme.primary;
      _size = size < 0 ? 1 : size;
      _style = theme.radius <= 16 ? 1 : 0;
      _typography = theme.typography;
      _font = theme.font;
      _font?.load().then((_) { if (mounted) setState(() {}); }).catchError((Object _) {});
      _backgroundSwatch = theme.backgroundSwatch;
      _homeColumns = theme.homeColumns ?? 1;
      _backgroundPhoto = theme.backgroundPhoto;
      _widgetColorIndex
        ..clear()
        ..addAll(theme.widgetColors);
      _petType = theme.petType;
      _petWidget = theme.petWidget;
      _petPlacement = theme.petPlacement;
      _section = 0;
      _stylesTab = 0;
    });
  }

  void _startNew() {
    setState(() {
      _editingId = null;
      _name = 'My Calm Week';
      _description = 'My own SuperCalendar look.';
      _price = 0;
      _pickedColor = AppColors.accents[0];
      _size = 1;
      _style = 0;
      _typography = AppThemeData.typographyClean;
      _font = null;
      _backgroundSwatch = null;
      _homeColumns = 1;
      _backgroundPhoto = null;
      _widgetColorIndex.clear();
      _petType = null;
      _petWidget = WidgetType.todo;
      _petPlacement = AppThemeData.petPlacementEdge;
      _section = 0;
      _stylesTab = 0;
    });
  }

  Future<void> _save({bool apply = false}) async {
    final app = AppScope.read(context);
    final name = TextEditingController(text: _name);
    final description = TextEditingController(text: _description);
    var price = _price;
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            16 + MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr(_editingId == null ? 'Save as template' : 'Update template'),
                style: AppText.s(15, weight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Text(tr('NAME'), style: AppText.label()),
              TextField(
                controller: name,
                style: AppText.s(14),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: tr('Template name'),
                ),
              ),
              const SizedBox(height: 12),
              Text(tr('DESCRIPTION'), style: AppText.label()),
              TextField(
                controller: description,
                style: AppText.s(13),
                decoration: InputDecoration(
                  isDense: true,
                  hintText: tr('What makes it yours?'),
                ),
              ),
              const SizedBox(height: 12),
              Text(tr('PRICE'), style: AppText.label()),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                children: [
                  for (final option in _prices)
                    FilterPill(
                      label: option == 0 ? 'Free' : '${option ~/ 1000},000đ',
                      selected: option == price,
                      onTap: () => setSheetState(() => price = option),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              PrimaryButton(
                label: apply ? 'Save & apply' : 'Save template',
                icon: LucideIcons.check,
                onTap: () => Navigator.pop(sheetContext, true),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    _name = name.text.trim().isEmpty ? _name : name.text.trim();
    _description = description.text.trim();
    _price = price;
    final template = app.createTemplate(
      id: _editingId,
      name: _name,
      description: _description,
      price: _price,
      preview: '🎨',
      theme: _draft,
    );
    if (template == null) {
      showAppSnack(context, 'Creating templates needs VIP');
      return;
    }
    if (apply) app.applyTemplate(template);
    setState(() {
      _editingId = template.id;
      _section = 2;
    });
    showAppSnack(
      context,
      apply
          ? trf('Template "{name}" saved and applied', {'name': template.name})
          : trf('Template "{name}" saved', {'name': template.name}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            PageHeader(
              title: 'Template Studio',
              subtitle: 'Build a dashboard that feels like you',
              // Opened from the VIP membership page, so it needs a way back.
              leading: Navigator.of(context).canPop()
                  ? RoundIconButton(
                      icon: LucideIcons.arrowLeft,
                      onTap: () => Navigator.of(context).pop(),
                    )
                  : Icon(LucideIcons.gem, size: 20, color: AppColors.primary),
              trailing: SizedBox(
                width: 55,
                child: PrimaryButton(
                  label: 'Save',
                  height: 31,
                  radius: 16,
                  onTap: _save,
                ),
              ),
            ),
            const SizedBox(height: 10),
            FilterPillRow(
              labels: const ['Canvas', 'Styles', 'Presets'],
              index: _section,
              onChanged: (i) => setState(() => _section = i),
            ),
            const SizedBox(height: 12),
            if (_section == 2)
              ..._presets(app)
            else ...[
              if (_section == 0) ...[_canvas(app), const SizedBox(height: 12)],
              _controls(app),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedActionButton(
                      icon: LucideIcons.wandSparkles,
                      label: 'SAVE & APPLY',
                      onTap: () => _save(apply: true),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ---- Presets: my templates ---------------------------------------------

  List<Widget> _presets(AppState app) {
    final mine = app.templates.createdBy(app.user.id);
    return [
      if (mine.isEmpty)
        const EmptyState(
          icon: LucideIcons.wandSparkles,
          message:
              'No templates yet.\nDesign one on the Canvas tab and press Save.',
        ),
      for (final template in mine)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: template.themeData.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        template.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.s(13, weight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      '${tr(template.priceLabel)} · '
                      '${tr(template.published ? 'Published' : 'Draft')}',
                      style: AppText.s(10, color: AppColors.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    SoftPill(
                      label: app.isTemplateApplied(template)
                          ? 'Applied'
                          : 'Apply',
                      icon: LucideIcons.check,
                      color: app.isTemplateApplied(template)
                          ? AppColors.green
                          : null,
                      textColor: app.isTemplateApplied(template)
                          ? AppColors.greenStrong
                          : null,
                      onTap: () {
                        app.applyTemplate(template);
                        showAppSnack(context, trf('{name} applied', {'name': template.name}));
                      },
                    ),
                    SoftPill(
                      label: 'Edit',
                      icon: LucideIcons.pencil,
                      onTap: () => _load(template),
                    ),
                    SoftPill(
                      label: template.published ? 'Unpublish' : 'Publish',
                      icon: template.published
                          ? LucideIcons.eyeOff
                          : LucideIcons.upload,
                      onTap: () {
                        final published = !template.published;
                        app.publishTemplate(template, published: published);
                        showAppSnack(
                          context,
                          published
                              ? trf('{name} published to the store', {'name': template.name})
                              : trf('{name} removed from the store', {'name': template.name}),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 4),
      OutlinedActionButton(
        icon: LucideIcons.plus,
        label: 'NEW TEMPLATE',
        onTap: _startNew,
      ),
      const SizedBox(height: 10),
      OutlinedActionButton(
        icon: LucideIcons.store,
        label: 'OPEN TEMPLATE STORE',
        onTap: () => pushInTab(context, const TemplateStoreScreen()),
      ),
      const SizedBox(height: 16),
      Center(
        child: GestureDetector(
          onTap: () async {
            final ok = await confirm(
              context,
              title: 'Switch back to Free?',
              message:
                  'For testing the Free plan. Your templates are kept; VIP '
                  'features lock again.',
              confirmLabel: 'Switch to Free',
            );
            if (ok) app.cancelVip();
          },
          child: Text(tr('Cancel VIP (test)'),
            style: AppText.s(10, color: AppColors.muted),
          ),
        ),
      ),
    ];
  }

  // ---- Canvas -------------------------------------------------------------

  Widget _canvas(AppState app) {
    final swatch = _backgroundSwatch;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: swatch == null ? AppColors.primarySoft : AppColors.accentSurface(swatch),
        image: _backgroundPhoto == null ? null : DecorationImage(image: backgroundPhotoProvider(_backgroundPhoto!), fit: BoxFit.cover),
        borderRadius: BorderRadius.circular(20), border: Border.all(color: _accent),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_name, style: AppText.cardTitle().copyWith(fontFamily: _font?.family)), const SizedBox(height: 8),
        IgnorePointer(child: HomeWidgetGrid(layout: app.layouts.home, previewTheme: _draft)),
      ]),
    );
  }

  // ---- Controls -----------------------------------------------------------

  Widget _controls(AppState app) {
    return Column(
      children: [
        // B4: sub-tab UI elements / Widget
        _StylesSubTabBar(
          selected: _stylesTab,
          onChanged: (i) => setState(() => _stylesTab = i),
        ),
        const SizedBox(height: 10),
        if (_stylesTab == 0) _uiElementsTab(app) else _widgetTab(app),
      ],
    );
  }

  // ---- UI elements tab (B1 color wheel + B3 background + layout + size + typography + style) ---

  Widget _uiElementsTab(AppState app) {
    return Column(
      children: [
        _sizeCard(),
        const SizedBox(height: 8),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 8.0;
            final width = constraints.maxWidth;
            final columnWidth = width < 548 ? width : (width - gap) / 2;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: columnWidth,
                  child: Column(
                    children: [
                      _colorsCard(),
                      const SizedBox(height: gap),
                      _typographyCard(),
                      const SizedBox(height: gap),
                      _backgroundCard(), // B3
                    ],
                  ),
                ),
                SizedBox(
                  width: columnWidth,
                  child: Column(
                    children: [
                      _layoutCard(),
                      const SizedBox(height: gap),
                      _styleCard(),
                      const SizedBox(height: gap),
                      AppCard(
                        color: AppColors.pink,
                        shadow: false,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              LucideIcons.wandSparkles,
                              size: 15,
                              color: AppColors.primary,
                            ),
                            const SizedBox(height: gap),
                            Text(
                              tr('Mix any style and save unlimited templates.'),
                              style: AppText.s(10, height: 1.3),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  // ---- Widget tab (B4: pet + per-widget color) ----------------------------

  Widget _widgetTab(AppState app) {
    // Widget types hiển thị trên Home
    final types = WidgetType.home;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Pet section
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _panelTitle('Choose a pet'),
              const SizedBox(height: 4),
              Text(
                tr('Pick a built-in pet for your widgets.'),
                style: AppText.s(10, color: AppColors.muted),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    // "None" option
                    _PetChip(
                      pet: null,
                      label: 'None',
                      selected: _petType == null || _petType == AppThemeData.petNone,
                      onTap: () => setState(() => _petType = AppThemeData.petNone),
                    ),
                    const SizedBox(width: 6),
                    for (final key in AppThemeData.petKeys) ...[
                      _PetChip(
                        pet: key,
                        label: key.replaceAll('_', ' '),
                        selected: _petType == key,
                        onTap: () => setState(() => _petType = key),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              TextButton.icon(onPressed: _importPet, icon: const Icon(Icons.add_photo_alternate_outlined), label: Text(tr('Add pet from device'))),
              DropdownButton<String>(isExpanded: true, value: WidgetType.home.contains(_petWidget) ? _petWidget : WidgetType.todo,
                items: [for (final type in WidgetType.home) DropdownMenuItem(value: type, child: Text(tr(type == WidgetType.snapshot ? 'Next 14 days' : WidgetType.labels[type]!)))],
                onChanged: (type) { if (type != null) setState(() => _petWidget = type); }),
              IgnorePointer(child: PetCard(type: _petType, placement: _petPlacement, child: CardTint(color: studioWidgetColor(_widgetColorIndex[_petWidget]), child: buildHomeWidget(_petWidget)))),
            ],
          ),
        ),
        const SizedBox(height: 8),

        // Pet placement
        if (_petType != null && _petType != AppThemeData.petNone) ...[
          _panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _panelTitle('Pet placement'),
                const SizedBox(height: 4),
                Text(
                  tr('Choose where to place the pet in the widget.'),
                  style: AppText.s(10, color: AppColors.muted),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _PlacementOption(
                        label: 'On the edge',
                        sublabel: 'pet sits on the top border',
                        selected: _petPlacement == AppThemeData.petPlacementEdge,
                        onTap: () => setState(
                          () => _petPlacement = AppThemeData.petPlacementEdge,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _PlacementOption(
                        label: 'In the corner',
                        sublabel: 'pet inside the widget',
                        selected: _petPlacement == AppThemeData.petPlacementCorner,
                        onTap: () => setState(
                          () => _petPlacement = AppThemeData.petPlacementCorner,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],

        // Per-widget color
        _panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _panelTitle('Widget color'),
              const SizedBox(height: 4),
              Text(
                tr('Choose a surface color for each widget.'),
                style: AppText.s(10, color: AppColors.muted),
              ),
              const SizedBox(height: 10),
              for (final type in types) ...[
                _WidgetColorRow(
                  type: type,
                  label: type == WidgetType.snapshot ? 'Next 14 days' : WidgetType.labels[type] ?? type,
                  swatches: _widgetSwatches,
                  selectedIndex: _widgetColorIndex[type],
                  onChanged: (idx) => setState(() {
                    if (idx == null) {
                      _widgetColorIndex.remove(type);
                    } else {
                      _widgetColorIndex[type] = idx;
                    }
                  }),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _panel({required Widget child}) => AppCard(
    shadow: false,
    borderColor: Colors.transparent,
    padding: const EdgeInsets.all(11),
    child: SizedBox(width: double.infinity, child: child),
  );

  Text _panelTitle(String text) =>
      Text(tr(text), style: AppText.s(12.5, weight: FontWeight.w700));

  // B1: color wheel + hex field
  Widget _colorsCard() {
    final hexStr = _pickedColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _panelTitle('Colors')),
              Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: _pickedColor,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.border),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Color wheel — tap để mở full picker
          GestureDetector(
            onTap: () => _openColorPicker(),
            child: _ColorWheelPreview(selected: _pickedColor),
          ),
          const SizedBox(height: 8),
          // Hex field
          GestureDetector(
            onTap: () => _openColorPicker(),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.subtle,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Text('#', style: AppText.s(11, color: AppColors.muted)),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Text(
                      hexStr,
                      style: AppText.s(11, weight: FontWeight.w600),
                    ),
                  ),
                  Icon(LucideIcons.pencil, size: 11, color: AppColors.muted),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openColorPicker() async {
    var temp = _pickedColor;
    final picked = await showDialog<Color>(
      context: context,
      builder: (ctx) => _ColorPickerDialog(initial: temp),
    );
    if (picked != null) setState(() => _pickedColor = picked);
  }

  // B3: App background — 5 pastel swatches + "Own photo"
  Widget _backgroundCard() {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _panelTitle('App background'),
          const SizedBox(height: 10),
          if (_backgroundPhoto case final String photo)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image(image: backgroundPhotoProvider(photo), width: double.infinity, height: 76, fit: BoxFit.cover),
              ),
            ),
          // Color / Own photo toggle
          Row(
            children: [
              Expanded(
                child: _BgTypeChip(
                  icon: LucideIcons.palette,
                  label: 'Color',
                  selected: _backgroundPhoto == null,
                  onTap: () => setState(() => _backgroundPhoto = null),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _BgTypeChip(
                  icon: LucideIcons.image,
                  label: 'Own photo',
                  selected: _backgroundPhoto != null,
                  onTap: _choosePhoto,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Swatches wrap at larger text sizes.
          Wrap(
            children: [
              // "None" = theme default
              GestureDetector(
                onTap: () => setState(() { _backgroundPhoto = null; _backgroundSwatch = null; }),
                child: Container(
                  width: 32,
                  height: 32,
                  margin: const EdgeInsets.only(right: 7),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _backgroundSwatch == null
                          ? AppColors.primary
                          : AppColors.border,
                      width: _backgroundSwatch == null ? 2 : 1,
                    ),
                  ),
                  child: _backgroundSwatch == null
                      ? Icon(LucideIcons.check, size: 14, color: AppColors.primary)
                      : null,
                ),
              ),
              for (var i = 0; i < _bgSwatchCount; i++)
                GestureDetector(
                  onTap: () => setState(() { _backgroundPhoto = null; _backgroundSwatch = i; }),
                  child: Container(
                    width: 32,
                    height: 32,
                    margin: const EdgeInsets.only(right: 7),
                    decoration: BoxDecoration(
                      color: AppColors.accentSurfaces[i],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _backgroundSwatch == i
                            ? AppColors.primary
                            : AppColors.border,
                        width: _backgroundSwatch == i ? 2 : 1,
                      ),
                    ),
                    child: _backgroundSwatch == i
                        ? Icon(LucideIcons.check, size: 14, color: AppColors.primary)
                        : null,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _importFont() async {
    try {
      final result = await FilePicker.platform.pickFiles(type: FileType.custom,
        allowedExtensions: ['ttf', 'otf'], withData: true);
      if (result == null) return;
      final file = result.files.single;
      final bytes = file.bytes;
      if (bytes == null) throw const FormatException();
      final font = TemplateFont.fromFile(file.name, bytes);
      await font.load();
      if (mounted) setState(() => _font = font);
    } catch (_) {
      if (mounted) showAppSnack(context, 'Could not load font');
    }
  }

  Widget _typographyCard() => _panel(child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _panelTitle('Typography'),
      TextButton(onPressed: () async {
        final picked = await pickOption(context, title: 'Typography',
          options: AppThemeData.typographies, current: _typography);
        if (mounted && picked != null) setState(() { _font = null; _typography = picked; });
      }, child: Text(_font?.name ?? _typography, style: AppText.s(13).copyWith(fontFamily: _font?.family))),
      TextButton.icon(onPressed: _importFont, icon: const Icon(Icons.file_upload_outlined),
        label: Text(tr('Import font from device'))),
    ],
  ));

  Widget _sizeCard() {
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _panelTitle('Widget size'),
          const SizedBox(height: 9),
          PillSwitch(
            labels: const ['SMALL', 'MEDIUM', 'LARGE'],
            index: _size,
            onChanged: (i) => setState(() => _size = i),
          ),
        ],
      ),
    );
  }

  Widget _layoutCard() {
    const options = [
      (2, 'Chia đôi'),
      (1, 'Xếp dọc'),
    ];

    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _panelTitle('Layout'),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _homeColumns = options[i].$1),
                    child: _LayoutOptionCard(
                      label: options[i].$2,
                      selected: _homeColumns == options[i].$1,
                      splitLayout: i == 0, // Chia đôi = 2 columns
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _styleCard() {
    const options = [
      (LucideIcons.layoutGrid, 'Soft cards'),
      (LucideIcons.squareRoundCorner, 'Round 16'),
    ];
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _panelTitle('Widget style'),
          for (var i = 0; i < options.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SoftPill(
                label: options[i].$2,
                icon: options[i].$1,
                color: i == _style
                    ? AppColors.primarySoft
                    : AppColors.background,
                textColor: i == _style ? AppColors.primary : AppColors.muted,
                onTap: () => setState(() => _style = i),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// B4: Styles sub-tab bar (UI elements / Widget)
// ---------------------------------------------------------------------------

class _StylesSubTabBar extends StatelessWidget {
  const _StylesSubTabBar({required this.selected, required this.onChanged});
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = ['UI elements', 'Widget'];
    const icons = [LucideIcons.layoutGrid, LucideIcons.appWindow];
    return Container(
      decoration: BoxDecoration(
        color: AppColors.subtle,
        borderRadius: BorderRadius.circular(14),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: i == selected ? AppColors.surface : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: i == selected ? softShadow : null,
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(
                        icons[i],
                        size: 13,
                        color: i == selected ? AppColors.primary : AppColors.muted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        tr(labels[i]),
                        style: AppText.s(
                          12,
                          weight: i == selected ? FontWeight.w700 : FontWeight.w500,
                          color: i == selected ? AppColors.primary : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// B1: Color wheel preview + dialog
// ---------------------------------------------------------------------------

/// Vòng màu thu nhỏ hiển thị trong card — tap để mở dialog đầy đủ.
class _ColorWheelPreview extends StatelessWidget {
  const _ColorWheelPreview({required this.selected});
  final Color selected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 90,
      child: CustomPaint(
        painter: _WheelPainter(),
        child: Center(
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: selected,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: softShadow,
            ),
          ),
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.height / 2 - 4;
    const steps = 360;
    const thickness = 12.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.butt;
    for (var i = 0; i < steps; i++) {
      final hue = i * 360 / steps;
      paint.color = HSVColor.fromAHSV(1, hue, 0.85, 0.9).toColor();
      final angle = (i * 2 * 3.14159265) / steps - 3.14159265 / 2;
      final next = ((i + 1) * 2 * 3.14159265) / steps - 3.14159265 / 2;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        angle,
        next - angle + 0.01,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WheelPainter old) => false;
}

/// Dialog chọn màu tự do: color wheel + hex input.
class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initial});
  final Color initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor _hsv;
  late TextEditingController _hexCtrl;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initial);
    _hexCtrl = TextEditingController(text: _hexString(_hsv.toColor()));
  }

  String _hexString(Color c) =>
      c.toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  void _onHexSubmit(String raw) {
    final clean = raw.replaceAll('#', '').trim();
    final value = clean.length == 6 ? int.tryParse('FF$clean', radix: 16) : null;
    setState(() {
      if (value != null) _hsv = HSVColor.fromColor(Color(value));
    });
  }

  @override
  Widget build(BuildContext context) {
    final color = _hsv.toColor();
    return AlertDialog(
      title: Text(tr('Choose color'), style: AppText.s(15, weight: FontWeight.w700)),
      content: SizedBox(
        width: 280,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Hue slider
            Row(
              children: [
                Text(tr('Hue'), style: AppText.label()),
                const SizedBox(width: 8),
                Expanded(
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 10,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
                    ),
                    child: Slider(
                      value: _hsv.hue,
                      min: 0,
                      max: 360,
                      activeColor: HSVColor.fromAHSV(1, _hsv.hue, 1, 1).toColor(),
                      inactiveColor: AppColors.border,
                      onChanged: (v) => setState(() {
                        _hsv = _hsv.withHue(v);
                        _hexCtrl.text = _hexString(_hsv.toColor());
                      }),
                    ),
                  ),
                ),
              ],
            ),
            // Saturation slider
            Row(
              children: [
                Text(tr('Sat'), style: AppText.label()),
                const SizedBox(width: 8),
                Expanded(
                  child: Slider(
                    value: _hsv.saturation,
                    activeColor: color,
                    inactiveColor: AppColors.border,
                    onChanged: (v) => setState(() {
                      _hsv = _hsv.withSaturation(v);
                      _hexCtrl.text = _hexString(_hsv.toColor());
                    }),
                  ),
                ),
              ],
            ),
            // Value slider
            Row(
              children: [
                Text(tr('Val'), style: AppText.label()),
                const SizedBox(width: 8),
                Expanded(
                  child: Slider(
                    value: _hsv.value,
                    activeColor: color,
                    inactiveColor: AppColors.border,
                    onChanged: (v) => setState(() {
                      _hsv = _hsv.withValue(v);
                      _hexCtrl.text = _hexString(_hsv.toColor());
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Hex input
            Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: AppColors.border),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _hexCtrl,
                    style: AppText.s(13),
                    decoration: InputDecoration(
                      isDense: true,
                      prefixText: '#',
                      hintText: 'HEX',
                    ),
                    onChanged: _onHexSubmit,
                    onSubmitted: _onHexSubmit,
                    onEditingComplete: () => _onHexSubmit(_hexCtrl.text),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('Cancel')),
        ),
        FilledButton(
          onPressed: RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(_hexCtrl.text.trim())
              ? () => Navigator.pop(context, _hsv.toColor()) : null,
          child: Text(tr('Apply')),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// B3: Background type chip
// ---------------------------------------------------------------------------

class _BgTypeChip extends StatelessWidget {
  const _BgTypeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Wrap(
          alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(icon, size: 13, color: selected ? AppColors.primary : AppColors.muted),
            const SizedBox(width: 5),
            Text(
              tr(label),
              style: AppText.s(11,
                weight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.primary : AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// B4: Pet chip, placement option, per-widget color row
// ---------------------------------------------------------------------------

class _PetChip extends StatelessWidget {
  const _PetChip({
    required this.pet,
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String? pet;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            if (pet == null) const Icon(Icons.close) else PixelPet(pet!),
            const SizedBox(height: 3),
            Text(
              tr(label),
              style: AppText.s(9, color: selected ? AppColors.primary : AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlacementOption extends StatelessWidget {
  const _PlacementOption({
    required this.label,
    required this.sublabel,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final String sublabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            if (selected)
              Icon(LucideIcons.check, size: 14, color: AppColors.primary)
            else
              const SizedBox(height: 14),
            const SizedBox(height: 4),
            Text(
              tr(label),
              style: AppText.s(11, weight: FontWeight.w700,
                  color: selected ? AppColors.primary : AppColors.text),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 2),
            Text(
              tr(sublabel),
              style: AppText.s(9, color: AppColors.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _WidgetColorRow extends StatelessWidget {
  const _WidgetColorRow({
    required this.type,
    required this.label,
    required this.swatches,
    required this.selectedIndex,
    required this.onChanged,
  });
  final String type;
  final String label;
  final List<Color> swatches;
  final int? selectedIndex;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 4,
      children: [
        SizedBox(
          width: 72,
          child: Text(
            tr(label),
            style: AppText.s(10.5),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        // "None" (inherit from theme)
        GestureDetector(
          key: ValueKey('reset-color-$type'),
          onTap: () => onChanged(null),
          child: Container(
            width: 24,
            height: 24,
            margin: const EdgeInsets.only(right: 5),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: selectedIndex == null ? AppColors.primary : AppColors.border,
                width: selectedIndex == null ? 2 : 1,
              ),
            ),
            child: selectedIndex == null
                ? Icon(LucideIcons.check, size: 11, color: AppColors.primary)
                : null,
          ),
        ),
        IconButton(key: ValueKey('custom-color-$type'), tooltip: tr('Custom color'),
          icon: Icon(Icons.colorize, color: selectedIndex != null && selectedIndex! > 5 ? Color(selectedIndex!) : AppColors.primary),
          onPressed: () async {
            final color = await showDialog<Color>(context: context,
              builder: (_) => _ColorPickerDialog(initial: studioWidgetColor(selectedIndex) ?? AppColors.primary));
            if (context.mounted && color != null) onChanged(color.toARGB32());
          }),
        for (var i = 0; i < swatches.length; i++)
          GestureDetector(
            onTap: () => onChanged(i),
            child: Container(
              width: 24,
              height: 24,
              margin: const EdgeInsets.only(right: 5),
              decoration: BoxDecoration(
                color: swatches[i],
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: selectedIndex == i ? AppColors.primary : AppColors.border,
                  width: selectedIndex == i ? 2 : 1,
                ),
              ),
              child: selectedIndex == i
                  ? Icon(LucideIcons.check, size: 11, color: AppColors.primary)
                  : null,
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// B2: Layout option card — thumbnail + label
// ---------------------------------------------------------------------------

/// Thumbnail card cho một lựa chọn layout. [splitLayout] = true vẽ 2 cột
/// cạnh nhau (Chia đôi); false vẽ các dải ngang xếp dọc (Xếp dọc).
class _LayoutOptionCard extends StatelessWidget {
  const _LayoutOptionCard({
    required this.label,
    required this.selected,
    required this.splitLayout,
  });

  final String label;
  final bool selected;
  final bool splitLayout;

  @override
  Widget build(BuildContext context) {
    final accent = selected ? AppColors.primary : AppColors.faint;
    final bg = selected ? AppColors.primarySoft : AppColors.background;
    final border = selected ? AppColors.primary : AppColors.border;

    return Column(
      children: [
        Container(
          height: 56,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: border, width: selected ? 1.5 : 1),
          ),
          padding: const EdgeInsets.all(8),
          child: splitLayout
              ? _SplitThumbnail(color: accent)
              : _StackedThumbnail(color: accent),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: AppText.s(10.5,
              weight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.primary : AppColors.muted),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

/// Thumbnail "Chia đôi": cột trái rộng + cột phải hẹp.
class _SplitThumbnail extends StatelessWidget {
  const _SplitThumbnail({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 5,
          child: Container(
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Expanded(
          flex: 3,
          child: Column(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Thumbnail "Xếp dọc": các dải ngang xếp chồng.
class _StackedThumbnail extends StatelessWidget {
  const _StackedThumbnail({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 3; i++)
          Expanded(
            child: Container(
              margin: EdgeInsets.only(bottom: i < 2 ? 3 : 0),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
      ],
    );
  }
}
