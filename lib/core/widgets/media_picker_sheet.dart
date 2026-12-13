import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../l10n/app_localizations.dart';
import 'option_picker_sheet.dart';

/// Спільний хелпер вибору зображення з галереї або камери пристрою
Future<XFile?> pickImageFromGalleryOrCamera(
  BuildContext context, {
  String? title,
  ImagePicker? picker,
}) async {
  final l10n = context.l10nRead;
  final source = await showOptionPickerSheet<ImageSource>(
    context: context,
    title: title ?? l10n.tr('Select Photo Source', 'Оберіть джерело фото'),
    selectedValue: ImageSource.gallery,
    items: [
      OptionPickerItem<ImageSource>(
        value: ImageSource.gallery,
        label: l10n.tr('Choose from Gallery', 'Обрати з галереї'),
        subtitle: l10n.tr(
          'Select an existing image from your device',
          'Обрати наявне зображення на пристрої',
        ),
        icon: Icons.photo_library_outlined,
      ),
      OptionPickerItem<ImageSource>(
        value: ImageSource.camera,
        label: l10n.tr('Take Photo', 'Зробити фото'),
        subtitle: l10n.tr(
          'Capture a new image with camera',
          'Зняти нове фото камерою',
        ),
        icon: Icons.photo_camera_outlined,
      ),
    ],
  );
  if (source == null) return null;

  final imagePicker = picker ?? ImagePicker();
  return imagePicker.pickImage(
    source: source,
    maxWidth: 1600,
    imageQuality: 85,
  );
}

enum _TripMediaSourceChoice {
  photoGallery,
  photoCamera,
  videoGallery,
  videoCamera,
}

/// Результат вибору фотографії або відеофайлу
class PickedMedia {
  final XFile file;
  final bool isVideo;

  const PickedMedia({
    required this.file,
    required this.isVideo,
  });
}

/// Вибір фотографії або відео з галереї чи камери пристрою
Future<PickedMedia?> pickPhotoOrVideo(
  BuildContext context, {
  String? title,
  ImagePicker? picker,
}) async {
  final l10n = context.l10nRead;
  final choice = await showOptionPickerSheet<_TripMediaSourceChoice>(
    context: context,
    title: title ?? l10n.tr('Add Photo or Video', 'Додати фото або відео'),
    selectedValue: _TripMediaSourceChoice.photoGallery,
    items: [
      OptionPickerItem<_TripMediaSourceChoice>(
        value: _TripMediaSourceChoice.photoGallery,
        label: l10n.tr('Photo from Gallery', 'Фото з галереї'),
        subtitle: l10n.tr(
          'Select an existing image from your device',
          'Обрати наявне зображення на пристрої',
        ),
        icon: Icons.photo_library_outlined,
      ),
      OptionPickerItem<_TripMediaSourceChoice>(
        value: _TripMediaSourceChoice.photoCamera,
        label: l10n.tr('Take Photo', 'Зробити фото'),
        subtitle: l10n.tr(
          'Capture a new image with camera',
          'Зняти нове фото камерою',
        ),
        icon: Icons.photo_camera_outlined,
      ),
      OptionPickerItem<_TripMediaSourceChoice>(
        value: _TripMediaSourceChoice.videoGallery,
        label: l10n.tr('Video from Gallery', 'Відео з галереї'),
        subtitle: l10n.tr(
          'Select an existing video from your device',
          'Обрати наявне відео на пристрої',
        ),
        icon: Icons.video_library_outlined,
      ),
      OptionPickerItem<_TripMediaSourceChoice>(
        value: _TripMediaSourceChoice.videoCamera,
        label: l10n.tr('Record Video', 'Записати відео'),
        subtitle: l10n.tr(
          'Record a new video clip with camera',
          'Зняти нове відео камерою',
        ),
        icon: Icons.videocam_outlined,
      ),
    ],
  );
  if (choice == null) return null;

  final mediaPicker = picker ?? ImagePicker();
  switch (choice) {
    case _TripMediaSourceChoice.photoGallery:
      final file = await mediaPicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      return file != null ? PickedMedia(file: file, isVideo: false) : null;
    case _TripMediaSourceChoice.photoCamera:
      final file = await mediaPicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 85,
      );
      return file != null ? PickedMedia(file: file, isVideo: false) : null;
    case _TripMediaSourceChoice.videoGallery:
      final file = await mediaPicker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 5),
      );
      return file != null ? PickedMedia(file: file, isVideo: true) : null;
    case _TripMediaSourceChoice.videoCamera:
      final file = await mediaPicker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(minutes: 5),
      );
      return file != null ? PickedMedia(file: file, isVideo: true) : null;
  }
}
