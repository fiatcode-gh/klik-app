import 'package:equatable/equatable.dart';

enum FlashMode {
  off,
  on,
  auto;

  FlashMode next() {
    switch (this) {
      case FlashMode.off:
        return FlashMode.on;
      case FlashMode.on:
        return FlashMode.auto;
      case FlashMode.auto:
        return FlashMode.off;
    }
  }
}
