import 'package:flutter_test/flutter_test.dart';
import 'package:klik/core/errors/failures.dart';

void main() {
  group('Failures', () {
    test('CameraFailure should have message', () {
      const failure = CameraFailure(message: 'Test error');

      expect(failure.message, 'Test error');
    });

    test('StorageFailure should have message', () {
      const failure = StorageFailure(message: 'Storage error');

      expect(failure.message, 'Storage error');
    });

    test('PermissionFailure should have message', () {
      const failure = PermissionFailure(message: 'Permission denied');

      expect(failure.message, 'Permission denied');
    });

    test('UnknownFailure should have message', () {
      const failure = UnknownFailure(message: 'Unknown error');

      expect(failure.message, 'Unknown error');
    });

    test('Failures should be equatable', () {
      const failure1 = CameraFailure(message: 'Error');
      const failure2 = CameraFailure(message: 'Error');

      expect(failure1, equals(failure2));
    });

    test('Failures with different messages should not be equal', () {
      const failure1 = CameraFailure(message: 'Error1');
      const failure2 = CameraFailure(message: 'Error2');

      expect(failure1, isNot(equals(failure2)));
    });
  });
}
