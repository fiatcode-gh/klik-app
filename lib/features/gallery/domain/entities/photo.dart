import 'package:equatable/equatable.dart';

class Photo extends Equatable {
  final String id;
  final String path;
  final DateTime dateTime;
  final int width;
  final int height;
  final int orientation;

  const Photo({
    required this.id,
    required this.path,
    required this.dateTime,
    required this.width,
    required this.height,
    required this.orientation,
  });

  bool get isLandscape => width > height;

  String get aspectRatio {
    final int gcdValue = _gcd(width, height);
    final int w = width ~/ gcdValue;
    final int h = height ~/ gcdValue;
    return '$w:$h';
  }

  int _gcd(int a, int b) {
    while (b != 0) {
      final int t = b;
      b = a % b;
      a = t;
    }
    return a;
  }

  Photo copyWith({
    String? id,
    String? path,
    DateTime? dateTime,
    int? width,
    int? height,
    int? orientation,
  }) {
    return Photo(
      id: id ?? this.id,
      path: path ?? this.path,
      dateTime: dateTime ?? this.dateTime,
      width: width ?? this.width,
      height: height ?? this.height,
      orientation: orientation ?? this.orientation,
    );
  }

  @override
  List<Object?> get props => [id, path, dateTime, width, height, orientation];
}
