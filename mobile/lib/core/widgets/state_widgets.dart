import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../app/theme/wastewise_colors.dart';
import 'primary_button.dart';

class LoadingState extends StatelessWidget {
  final String message;

  const LoadingState({super.key, this.message = 'Loading WasteWise data...'});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: WasteWiseColors.leafBright),
            const SizedBox(height: 16),
            Text(message, style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: WasteWiseColors.forestCard,
                border: Border.all(color: WasteWiseColors.forestBorder),
              ),
              child: Icon(icon, size: 32, color: WasteWiseColors.leafBright),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: WasteWiseColors.naturalIvory,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13.5),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              SizedBox(
                width: 220,
                child: PrimaryButton(label: actionLabel!, onPressed: onAction, height: 48),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 46, color: WasteWiseColors.warningAmber),
            const SizedBox(height: 14),
            const Text(
              'Unable to load data',
              style: TextStyle(
                color: WasteWiseColors.naturalIvory,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 13),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: 180,
              child: SecondaryButton(label: 'Retry', leadingIcon: Icons.refresh_rounded, onPressed: onRetry),
            ),
          ],
        ),
      ),
    );
  }
}

Future<bool> showConfirmationDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: WasteWiseColors.forestSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: WasteWiseColors.forestBorder),
      ),
      title: Text(title, style: const TextStyle(color: WasteWiseColors.naturalIvory, fontWeight: FontWeight.w700)),
      content: Text(message, style: const TextStyle(color: WasteWiseColors.sageGreen)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text(cancelLabel, style: const TextStyle(color: WasteWiseColors.sageGreen)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: WasteWiseColors.leafBright,
            foregroundColor: WasteWiseColors.midnightForest,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<T?> showWasteWiseBottomSheet<T>(
  BuildContext context, {
  required String title,
  required Widget child,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: WasteWiseColors.forestSurface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: WasteWiseColors.forestBorder,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: WasteWiseColors.naturalIvory,
              fontSize: 19,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  );
}

class ImageUploadComponent extends StatelessWidget {
  final List<XFile> selectedImages;
  final ValueChanged<List<XFile>> onImagesChanged;
  final int maxImages;

  const ImageUploadComponent({
    super.key,
    required this.selectedImages,
    required this.onImagesChanged,
    this.maxImages = 4,
  });

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, imageQuality: 80, maxWidth: 1600);
    if (picked != null && selectedImages.length < maxImages) {
      onImagesChanged([...selectedImages, picked]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: () => _pickImage(ImageSource.gallery),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            decoration: BoxDecoration(
              color: WasteWiseColors.forestCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: WasteWiseColors.leafBright.withValues(alpha: 0.45)),
            ),
            child: Column(
              children: [
                const Icon(Icons.add_a_photo_outlined, size: 34, color: WasteWiseColors.leafBright),
                const SizedBox(height: 10),
                const Text(
                  'Upload Waste Photographs',
                  style: TextStyle(
                    color: WasteWiseColors.naturalIvory,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Add up to $maxImages clear photos (${selectedImages.length}/$maxImages selected)',
                  style: const TextStyle(color: WasteWiseColors.sageGreen, fontSize: 12.5),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: () => _pickImage(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18, color: WasteWiseColors.leafBright),
                      label: const Text('Gallery', style: TextStyle(color: WasteWiseColors.leafBright)),
                    ),
                    const SizedBox(width: 12),
                    TextButton.icon(
                      onPressed: () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18, color: WasteWiseColors.leafBright),
                      label: const Text('Camera', style: TextStyle(color: WasteWiseColors.leafBright)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (selectedImages.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: List.generate(selectedImages.length, (i) {
              return Chip(
                backgroundColor: WasteWiseColors.forestCardElevated,
                side: const BorderSide(color: WasteWiseColors.forestBorder),
                label: Text(
                  selectedImages[i].name,
                  style: const TextStyle(color: WasteWiseColors.naturalIvory, fontSize: 12),
                ),
                deleteIcon: const Icon(Icons.close, size: 16, color: WasteWiseColors.sageGreen),
                onDeleted: () {
                  final next = [...selectedImages]..removeAt(i);
                  onImagesChanged(next);
                },
              );
            }),
          ),
        ],
      ],
    );
  }
}
