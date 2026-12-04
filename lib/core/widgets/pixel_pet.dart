import 'package:flutter/material.dart';
import 'package:flutter_application/app/theme/app_theme_data.dart';
import 'package:flutter_application/core/services/background_photo.dart';

class PixelPet extends StatelessWidget {
  const PixelPet(this.type, {super.key});
  final String type;

  @override
  Widget build(BuildContext context) {
    final ImageProvider image;
    if (AppThemeData.petKeys.contains(type)) {
      image = AssetImage('assets/pets/$type.png');
    } else if (type.startsWith('data:image/')) {
      image = backgroundPhotoProvider(type);
    } else {
      return const SizedBox.shrink();
    }
    return Image(image: image, width: 42, height: 30, fit: BoxFit.contain,
      alignment: Alignment.bottomCenter, filterQuality: FilterQuality.none,
      excludeFromSemantics: true, errorBuilder: (_, _, _) => const SizedBox.shrink());
  }
}

class PetCard extends StatelessWidget {
  const PetCard({super.key, required this.type, required this.placement, required this.child});
  final String? type;
  final String placement;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (type == null || type == AppThemeData.petNone) return child;
    final edge = placement == AppThemeData.petPlacementEdge;
    return Stack(children: [
      Padding(padding: EdgeInsets.only(top: edge ? 28 : 0), child: child),
      Positioned(right: 10, top: edge ? 0 : null, bottom: edge ? null : 4,
        child: IgnorePointer(child: PixelPet(type!))),
    ]);
  }
}
