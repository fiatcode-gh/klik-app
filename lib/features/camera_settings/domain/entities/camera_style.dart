// ignore_for_file: constant_identifier_names

enum CameraStyle {
  s1_01('S1 01', 'assets/film_luts/s1_01_velvia50.png'),
  s1_02('S1 02', 'assets/film_luts/s1_02_provia100f.png'),
  s2_01('S2 01', 'assets/film_luts/s2_01_portra400.png'),
  s2_02('S2 02', 'assets/film_luts/s2_02_ektar100.png'),
  s3_01('S3 01', 'assets/film_luts/s3_01_trix400.png');

  final String displayName;
  final String lutAssetPath;

  const CameraStyle(this.displayName, this.lutAssetPath);
}
