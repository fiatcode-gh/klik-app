enum CaptureFormat {
  jpeg(supportsStyleApplication: true),
  raw(supportsStyleApplication: false);

  final bool supportsStyleApplication;

  const CaptureFormat({required this.supportsStyleApplication});
}
