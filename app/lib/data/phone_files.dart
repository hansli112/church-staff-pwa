/// Files on the phone, by path. The web build has none and never asks.
library;

export 'phone_files_stub.dart' if (dart.library.io) 'phone_files_io.dart';
