import 'package:flutter/material.dart';

import '/backend/supabase/supabase.dart';
import '/flutter_flow/flutter_flow_util.dart';
import '/flutter_flow/upload_data.dart';

Future<({FFUploadedFile file, String url})?> subirImagenSubcategoria(
  BuildContext context,
) async {
  final selectedMedia = await selectMediaWithSourceBottomSheet(
    context: context,
    storageFolderPath: 'subcategorias',
    allowPhoto: true,
  );
  if (!context.mounted || selectedMedia == null || selectedMedia.isEmpty) {
    return null;
  }
  if (!selectedMedia.every(
    (media) => validateFileFormat(media.storagePath, context),
  )) {
    return null;
  }

  final urls = await uploadSupabaseStorageFiles(
    bucketName: 'archivos',
    selectedFiles: selectedMedia,
  );
  if (urls.length != selectedMedia.length || urls.isEmpty) return null;

  final media = selectedMedia.first;
  return (
    file: FFUploadedFile(
      name: media.storagePath.split('/').last,
      bytes: media.bytes,
      height: media.dimensions?.height,
      width: media.dimensions?.width,
      blurHash: media.blurHash,
      originalFilename: media.originalFilename,
    ),
    url: urls.first,
  );
}
