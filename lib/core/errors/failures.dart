import 'package:equatable/equatable.dart';

abstract class Failure extends Equatable {
  final String? message;

  const Failure({this.message});

  @override
  List<Object?> get props => [message];
}

class CameraFailure extends Failure {
  const CameraFailure({super.message});
}

class StorageFailure extends Failure {
  const StorageFailure({super.message});
}

class PermissionFailure extends Failure {
  const PermissionFailure({super.message});
}

class UnknownFailure extends Failure {
  const UnknownFailure({super.message});
}
