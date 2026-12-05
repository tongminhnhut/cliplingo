/// Supported clip extensions (lower-case, no dot). Compare
/// case-insensitively.
const Set<String> supportedClipExtensions = {'mp4', 'mov', 'm4v', 'webm'};

/// 200 MB (binary). Inclusive. Checked in `ClipImportRepositoryImpl`.
const int maxClipSizeBytes = 200 * 1024 * 1024;

/// 3 minutes. Inclusive. Checked in `ClipImportCubit.previewLoaded`.
const Duration maxClipDuration = Duration(minutes: 3);
